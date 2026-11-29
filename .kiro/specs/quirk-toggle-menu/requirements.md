# Requirements Document

## Introduction

The `quirk-toggle-menu` feature gives Day 1 of *Atlantis: Lost Souls* a video-ready overlay panel that
shows and lets the player flip each of the six existing `PS1Settings` hardware quirks, and a Master
volume slider. The hackathon video must show the effects toggle in its first 30 seconds (per
`hackathon.md`), so this panel is the on-screen proof that "the PS1 is dead. We brought its GPU back to
life." It is a thin UI layer only: it shows and flips the booleans that `ps1-renderer-core` and
`ps1-post-process` already defined on `PS1Settings`, and it calls the Master volume setter that
`audio-atmosphere` already added to `AudioManager`. It adds no new quirk, no new shader, and no new
autoload.

**Builds on (consumed unchanged):** `ps1-renderer-core`, `ps1-post-process` (`PS1Settings`, `PS1Viewport`,
`apply_to`), `first-person-controller` (`Player`), `stalker-enemy` (`Stalker`, `day1_scene.gd`'s existing
key 1-6 handler `_flip_quirk`), `audio-atmosphere` (`AudioManager.set_master_volume`,
`AudioManager.reset`) and `ship-dressing` (level dressing, already merged into this branch; it changes no
input or UI code). This spec is game-side only: all new code lives under `game/lost_souls/ui/` and in
`game/lost_souls/level/day1_scene.gd` and `day1_hud.gd`. The addon `game/addons/ps1_resurrect/` stays
untouched, including its `demo/` scenes and their own key 1-6 handlers, which are unrelated to Day 1.

**The known issue this spec closes:** `docs/progress.md` (audio-atmosphere session) records that
`AudioManager.reset()` sets the `Master` bus back to `DEFAULT_BUS_DB` on every restart, and that "the
future volume slider in the quirk-toggle menu must re-apply the player's saved level after every
restart." This spec is that fix: the chosen Master level is re-applied after every `AudioManager.reset()`
call that Day1Scene makes during one scene instance's lifetime.

**Why Tab, not Esc:** `day1_scene.gd`'s `_handle_capture` already binds `ui_cancel` (Esc) to releasing
the mouse while it is captured, for click-to-capture. Reusing Esc for the panel would collide with that
existing release gesture, so the panel opens and closes on a new Input Map action bound to Tab. Tab is
also Godot's built-in `ui_focus_next`, so the panel marks the Tab press as handled and removes keyboard
focus from its controls (Requirement 1).

**Why the mouse re-capture waits for a click:** `PS1Viewport`'s full-window `Present` control sits over
the game content and already intercepts input before `_unhandled_input` would see it, and
`day1_scene.gd`'s `_handle_capture` only re-captures the mouse on a mouse-button press, never
automatically, because the web build's pointer lock API only grants capture inside a user gesture.
Closing the panel therefore leaves the mouse released until the player's next click.

**Hackathon scope boundary:** this spec covers only the six existing quirks (vertex jitter, texture
warping, depth fog, post-process, colour banding, dithering) and the Master volume slider.

## Glossary

- **Quirk_Panel**: The new `CanvasLayer`-based overlay scene and script `Day1QuirkPanel` under
  `game/lost_souls/ui/`, listing the six Quirk_Row entries and the Volume_Slider, opened and closed by
  the Panel_Toggle_Action.
- **Panel_Toggle_Action**: The new Input Map action `ps1_toggle_panel` (default key Tab) that opens the
  Quirk_Panel when closed and closes it when open. Distinct from the existing `ui_cancel` (Esc).
- **Quirk_Row**: One line of the Quirk_Panel for a single `PS1Settings` boolean, showing its name, its
  live ON/OFF state, and the one-line hardware-cause text for that quirk. Its name is a `Button` (the
  click target), its state is a `Label`, and its cause is a `Label`. The three controls of one row are
  three cells of one line of the Quirk_Grid.
- **Panel_Layout**: The container-only node tree of the Quirk_Panel: `Day1QuirkPanel` (`CanvasLayer`) >
  `Panel` (about 680 x 270 px, centred in the window) > `Margin` (`MarginContainer`, 12 px on every
  side) > `Content` (`VBoxContainer`) > [`Title` (`Label`, "PS1 SETTINGS  -  Tab to close"),
  `Quirk_Grid` (`GridContainer`, `columns = 3`, six rows), `VolumeRow` (`HBoxContainer`: `Label`
  "Master volume" and the Volume_Slider)]. No control carries a hand-placed offset inside the `Panel`.
- **Quirk_Grid**: The `GridContainer` (3 columns) inside the Panel_Layout that holds the six Quirk_Row
  entries: column 1 the name `Button`, column 2 the ON/OFF `Label` with a fixed minimum width of about
  44 px, column 3 the cause `Label` in a dimmer colour (about 0.6 grey) at font size 14.
- **Window_Layout_Size**: The 1152x648 window in which the HUD `CanvasLayer` lays out. The Quirk_Panel
  is a child of that layer, so it is laid out in window pixels, outside `PS1Viewport` and independent of
  its 320x240 internal resolution.
- **Quirk_Row_Signal**: The Quirk_Panel signal `quirk_row_pressed(key: StringName)`, emitted when a
  Quirk_Row is clicked. `key` is the `PS1Settings` boolean property name.
- **PS1Settings**: The existing addon resource (`game/addons/ps1_resurrect/ps1_settings.gd`) holding the
  six quirk booleans (`snap_enabled`, `affine_enabled`, `fog_enabled`, `post_enabled`, `quant_enabled`,
  `dither_enabled`) and `apply_to(viewport)`, consumed unchanged by this spec.
- **Day1Scene**: The existing top-level scene controller (`game/lost_souls/level/day1_scene.gd`) that
  owns the single `PS1Settings` instance for Day 1.
- **Set_Quirk**: The new `Day1Scene` method `set_quirk(key: StringName)`. It flips the named boolean on
  PS1Settings, calls `settings.apply_to(viewport)`, and calls the Quirk_Panel's `refresh()`. It is the
  only code path that changes a quirk boolean on Day 1.
- **Chase_Countdown**: The 2 s delay counted by `Day1Scene.advance_chase_start` after the clue note is
  first closed.
- **AudioManager**: The existing second autoload (`game/lost_souls/audio/audio_manager.gd`) exposing
  `set_master_volume(linear: float)` and `reset()`, consumed unchanged.
- **Volume_Slider**: The Quirk_Panel's horizontal slider for the Master volume, linear 0.0 to 1.0.
- **Saved_Volume**: The linear Master volume chosen through the Volume_Slider, held in memory by
  Day1Scene so it can be re-applied after `AudioManager.reset()` without a new autoload.
- **Pause_On_Open**: The Player and the Stalker stop moving and reacting while the Quirk_Panel is open,
  implemented through `process_mode`, and reversed when the Quirk_Panel closes.
- **Hint_Line**: The one-line HUD text "Tab: PS1 settings" shown for a few seconds after Day 1 starts,
  driven by a `delta`-counted timer with no tween.

## Requirements

### Requirement 1: Opening and closing the Quirk_Panel

**User Story:** As a player (and as a judge watching the video), I want a key that opens an overlay
showing the PS1 quirks, so that I can see and change the retro effects without hunting for a menu.

#### Acceptance Criteria

1. THE project SHALL define a Panel_Toggle_Action in the Input Map, bound to the Tab key by default, and
   distinct from the existing `ui_cancel` action.
2. WHEN the Panel_Toggle_Action is pressed WHILE the Quirk_Panel is closed, THE Quirk_Panel SHALL become
   visible and SHALL display the current state of every Quirk_Row and the Volume_Slider.
3. WHEN the Panel_Toggle_Action is pressed WHILE the Quirk_Panel is open, THE Quirk_Panel SHALL become
   hidden.
4. WHEN the Quirk_Panel becomes visible, THE Day1Scene SHALL set the mouse mode to visible.
5. WHEN the Quirk_Panel becomes hidden, THE Day1Scene SHALL leave the mouse released until the next
   mouse-button press, consistent with the existing click-to-capture behavior in `_handle_capture`.
6. IF the Panel_Toggle_Action is pressed WHILE the Day1Scene is ended, caught, or in the door-closing
   sequence, THEN THE Day1Scene SHALL ignore the press and keep the Quirk_Panel closed. THE Day1Scene
   SHALL evaluate this condition before it evaluates the Panel_Toggle_Action.
7. WHEN the Day1Scene handles a Panel_Toggle_Action press, THE Day1Scene SHALL mark the input event as
   handled on its viewport, so the built-in `ui_focus_next` behavior of Tab does not also run.
8. THE Quirk_Panel SHALL set the focus mode of every Quirk_Row button and of the Volume_Slider to
   `FOCUS_NONE`, so Space and Enter cannot press a Quirk_Row.

### Requirement 2: Pausing gameplay while the Quirk_Panel is open

**User Story:** As a player, I want the game to stop while I am adjusting settings, so that the stalker
cannot catch me and my position does not drift while I am looking at the menu.

#### Acceptance Criteria

1. WHEN the Quirk_Panel becomes visible, THE Day1Scene SHALL set the Player's `process_mode` to
   `PROCESS_MODE_DISABLED`.
2. WHEN the Quirk_Panel becomes visible AND a Stalker instance exists, THE Day1Scene SHALL set that
   Stalker's `process_mode` to `PROCESS_MODE_DISABLED`.
3. WHEN the Quirk_Panel becomes hidden, THE Day1Scene SHALL restore the Player's `process_mode` to the
   value it had before the Quirk_Panel opened.
4. WHEN the Quirk_Panel becomes hidden AND a Stalker instance exists, THE Day1Scene SHALL restore that
   Stalker's `process_mode` to the value it had before the Quirk_Panel opened.
5. IF the Player or the Stalker was already `PROCESS_MODE_DISABLED` before the Quirk_Panel opened (for
   example during the catch sequence), THEN closing the Quirk_Panel SHALL leave that node
   `PROCESS_MODE_DISABLED`.
6. THE Quirk_Panel's own processing SHALL continue WHILE the Quirk_Panel is open, so that its Quirk_Row
   states and the Hint_Line timer are unaffected by the Player and Stalker pause.
7. WHILE the Quirk_Panel is open, THE Day1Scene SHALL skip the Chase_Countdown and the interact and
   look-at checks, and WHEN the Quirk_Panel closes, THE Day1Scene SHALL resume the Chase_Countdown from
   the elapsed time it had when the Quirk_Panel opened.
8. WHILE the Quirk_Panel is open, THE Day1Scene SHALL ignore mouse-look and click-to-capture input.

### Requirement 3: Quirk rows reflect and toggle the six PS1Settings booleans

**User Story:** As a player, I want one row per retro effect that shows whether it is on and lets me
click it to flip it, so that I can compare the PS1 look against the modern look effect by effect.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL display exactly six Quirk_Row entries, one for each of `snap_enabled`,
   `affine_enabled`, `fog_enabled`, `post_enabled`, `quant_enabled`, and `dither_enabled` on the active
   PS1Settings instance.
2. THE Quirk_Panel SHALL show, for every Quirk_Row, a label naming the quirk, an ON or OFF indicator
   matching the current boolean value, and one line naming the hardware cause of that quirk, worded from
   `ps1-fidelity.md`.
3. WHEN a Quirk_Row is clicked, THE Quirk_Panel SHALL emit the Quirk_Row_Signal with that row's key and
   SHALL NOT change any PS1Settings value itself.
4. WHEN `set_quirk` is called with the key of a quirk boolean, THE Day1Scene SHALL flip that boolean,
   SHALL call `settings.apply_to(viewport)`, and SHALL call the Quirk_Panel's `refresh()`, so the change
   is visible within one rendered frame and the Quirk_Row shows the new state.
5. WHEN a key 1-6 press is received, WHETHER the Quirk_Panel is open or closed, THE Day1Scene SHALL call
   `set_quirk` with the matching quirk key.
6. WHEN the Day1Scene receives the Quirk_Row_Signal, THE Day1Scene SHALL call `set_quirk` with the
   signal's key.
7. WHEN the Quirk_Panel opens, THE Quirk_Panel SHALL refresh all six Quirk_Row indicators from
   PS1Settings.
8. THE Quirk_Panel SHALL read no PS1Settings field other than the six quirk booleans.

### Requirement 4: Master volume slider and survival across reset

**User Story:** As a player, I want a volume slider in the same panel, so that I can set a comfortable
listening level, and I want that level to still be in effect if the audio is reset.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL display a Volume_Slider ranging linearly from 0.0 to 1.0.
2. WHEN the Quirk_Panel becomes visible, THE Volume_Slider SHALL show the current Saved_Volume.
3. WHEN the Volume_Slider's value changes, THE Quirk_Panel SHALL call
   `AudioManager.set_master_volume` with the new value and SHALL cause the Day1Scene to update the
   Saved_Volume to that value.
4. WHEN Day1Scene calls `AudioManager.reset()` AFTER a Saved_Volume has been set at least once, THE
   Day1Scene SHALL call `AudioManager.set_master_volume` with the Saved_Volume immediately after that
   `reset()` call.
5. IF no Saved_Volume has been set yet, THEN THE Day1Scene SHALL leave the Master bus at the default
   level `AudioManager.reset()` already sets.
6. THE Saved_Volume SHALL be held in memory only, by Day1Scene, and SHALL NOT be written to disk, to
   `user://`, or over the network.

### Requirement 5: Hint line for the hackathon video

**User Story:** As a judge watching the submission video, I want an on-screen hint pointing at the
toggle key early in the clip, so that I know the effects panel exists without narration.

#### Acceptance Criteria

1. WHEN Day1Scene finishes mounting the level, THE Day1Hud SHALL show a Hint_Line reading
   "Tab: PS1 settings".
2. THE Hint_Line SHALL be driven by a `delta`-accumulated timer, with no `Tween` and no fade.
3. WHEN the Hint_Line's shown duration of 5 seconds has elapsed, THE Day1Hud SHALL hide the Hint_Line.
4. IF the Panel_Toggle_Action opens the Quirk_Panel WHILE the Hint_Line is visible, THEN THE Day1Hud
   SHALL hide the Hint_Line immediately.

### Requirement 6: PS1-faithful presentation of the Quirk_Panel

**User Story:** As a player who cares about the retro aesthetic, I want the settings panel itself to look
like it belongs on a PS1, so that opening it does not break the mood the rest of the game sets.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL be drawn on a `CanvasLayer` above the `PS1Viewport`, mirroring the existing
   `Day1Hud` layering, so its text renders at native window resolution rather than being downscaled to
   the internal render resolution.
2. THE Quirk_Panel SHALL use the project's default font for every label, the same as Day1Hud.
3. THE Quirk_Panel SHALL change no property with a `Tween` and SHALL use no smoothed or animated
   transition when it opens, closes, or updates a Quirk_Row.
4. THE Quirk_Panel SHALL be built with the Panel_Layout, using only container nodes inside the `Panel`
   and no hand-placed offsets, so that no two controls overlap.
5. WHEN the Quirk_Panel is laid out at the Window_Layout_Size, THE Quirk_Panel SHALL place the global
   rectangle of the Quirk_Grid and of the `VolumeRow` fully inside the global rectangle of the `Panel`,
   and SHALL place the top of the `VolumeRow` below the bottom of the Quirk_Grid.
6. THE Quirk_Grid SHALL show, for each Quirk_Row, the ON state in a light colour and the OFF state in a
   dim red, and SHALL show the cause text in a dimmer colour (about 0.6 grey) at font size 14.
7. THE Quirk_Panel SHALL show a title `Label` reading "PS1 SETTINGS  -  Tab to close" above the
   Quirk_Grid.
8. WHEN the Quirk_Panel is laid out at the Window_Layout_Size, THE Quirk_Panel SHALL place the bottom of
   the `VolumeRow` plus the 12 px Margin within about 6 px of the bottom of the `Panel`, so that no
   empty band remains under the Volume_Slider.

### Requirement 7: Addon independence

**User Story:** As the addon's maintainer, I want the PS1 Resurrect addon to stay usable by other
projects, so that adding a game-specific menu never creates a dependency from the addon back into the
game.

#### Acceptance Criteria

1. THE Quirk_Panel script and scene SHALL be located under `game/lost_souls/ui/`.
2. THE addon directory `game/addons/ps1_resurrect/` SHALL contain no reference to the Quirk_Panel, to
   Day1Scene, to Day1Hud, or to AudioManager.
3. THE implementation of this feature SHALL leave every file under `game/addons/ps1_resurrect/`
   unchanged.
4. THE Day1Scene and the Quirk_Panel SHALL reference PS1Settings and PS1Viewport only through the public
   members and methods those classes already expose (`apply_to`, and the six booleans).

## Out of Scope

- Saving any setting to disk, to `user://`, or over the network (globally out of scope per `security.md`).
- Any quirk other than the six named in Requirement 3; no new addon quirk or shader value.
- Any change to `game/addons/ps1_resurrect/`, including its `demo/` scenes and their own key 1-6 handlers.
- A low-resolution bitmap font for the panel; the default font is used (a bitmap font may be a later
  asset task).
- Verifying Tab and pointer lock in the web build; that check belongs to spec 9 (web export).
- Gamepad input for the Quirk_Panel; only the existing Input Map keyboard/mouse actions are used.
- Localization or any language other than English.
- A new autoload. The Saved_Volume and panel state live on Day1Scene or the Quirk_Panel.
- Changing the numeric tuning fields on PS1Settings; the panel only flips the six booleans.
- Keeping the Saved_Volume across `reload_current_scene()`; a restart builds a fresh Day1Scene and
  starts with the panel closed and the default volume.

## Open Questions

None.

## Risks

1. **Web pointer lock requires a user gesture.** Closing the panel does not re-capture the mouse; the
   existing click-to-capture path does, so the panel adds no script-initiated capture.
2. **`process_mode` pause versus AudioManager.** `PROCESS_MODE_DISABLED` on the Player and the Stalker
   does not pause `AudioManager`, so ambience, drips, and the groan keep scheduling while the panel is
   open. This is accepted so the player still hears the game while adjusting the Volume_Slider.
3. **Day1Scene processing while the panel is open.** `advance_chase_start` and the interact checks run
   from `Day1Scene._process`, which `process_mode` on the Player and Stalker does not stop. Requirement
   2.7 gates them explicitly.
4. **Tab doubles as `ui_focus_next`.** Without Requirement 1.7 and 1.8, Tab or Space could move focus to
   a row button and press it. Both are tested.

## Resolved Decisions

1. **Panel_Toggle_Action key:** Tab, not Esc, because Esc already releases the mouse in `day1_scene.gd`.
   A new Input Map action is added rather than hardcoding the key, per `tech.md`.
2. **Pause mechanism:** `process_mode = PROCESS_MODE_DISABLED` on the Player and the Stalker, restored to
   each node's prior value on close, rather than `get_tree().paused`.
3. **Saved_Volume location:** a field on `Day1Scene`, which already owns the one `PS1Settings` instance
   and already calls `AudioManager.reset()` and `start()` in `_bind_audio()`.
4. **Single quirk path:** `Day1Scene.set_quirk(key)` flips the boolean, applies it, and refreshes the
   panel. Keys 1-6 and the panel's row click both go through it, so no addon signal is needed.
5. **Hint_Line duration:** 5 seconds.
6. **Quirk_Panel visuals:** reuses the `Day1Hud`-style dark panel background (`StyleBoxFlat`) and the
   project's default font.
7. **Panel layout (spec fix):** the first layout (a 300x220 panel with hand-placed rows) was too small
   at 1152x648: the rows' minimum width was 500 px, so text spilled past the background and the bottom
   anchored `VolumeRow` overlapped the Dithering row. The panel is now about 680 x 270 and container-only
   (Panel_Layout). The HUD `CanvasLayer` lays out in the 1152x648 window, outside `PS1Viewport`, so the
   320x240 internal resolution is not a layout constraint for the panel.
