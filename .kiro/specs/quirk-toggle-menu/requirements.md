# Requirements Document

## Introduction

The `quirk-toggle-menu` feature gives Day 1 of *Atlantis: Lost Souls* a video-ready overlay panel that
shows and lets the player flip each of the six existing `PS1Settings` hardware quirks, and a Master
volume slider. The hackathon video must show the effects toggle in its first 30 seconds (per
`hackathon.md`), so this panel is the on-screen proof that "the PS1 is dead. We brought its GPU back to
life." It is a thin UI layer only: it reads and flips the booleans that `ps1-renderer-core` and
`ps1-post-process` already defined on `PS1Settings`, and it calls the Master volume setter that
`audio-atmosphere` already added to `AudioManager`. It adds no new quirk, no new shader, and no new
autoload.

**Builds on (consumed unchanged):** `ps1-renderer-core`, `ps1-post-process` (`PS1Settings`, `PS1Viewport`,
`apply_to`), `first-person-controller` (`Player`), `stalker-enemy` (`Stalker`, `day1_scene.gd`'s existing
key 1-6 handler `_flip_quirk`), and `audio-atmosphere` (`AudioManager.set_master_volume`,
`AudioManager.reset`). This spec is game-side only: all new code lives under `game/lost_souls/ui/`. It
does not touch `game/addons/ps1_resurrect/`.

**The known issue this spec closes:** `docs/progress.md` (audio-atmosphere session) records that
`AudioManager.reset()` sets the `Master` bus back to `DEFAULT_BUS_DB` on every restart, and that "the
future volume slider in the quirk-toggle menu must re-apply the player's saved level after every
restart." This spec is that fix: the chosen Master level is re-applied after every `AudioManager.reset()`
call reachable during Day 1 (level start and the catch-restart path), so a player's volume choice
survives a restart instead of reverting with no SFX/Ambience fade.

**Why Tab, not Esc:** `day1_scene.gd`'s `_handle_capture` already binds `ui_cancel` (Esc) to releasing
the mouse while it is captured, for click-to-capture. Reusing Esc for the panel would collide with that
existing release gesture, so the panel opens and closes on a new Input Map action bound to Tab.

**Why the mouse re-capture waits for a click:** `PS1Viewport`'s full-window `Present` control sits over
the game content and already intercepts input before `_unhandled_input` would see it (documented in
`first-person-controller`'s progress notes), and `day1_scene.gd`'s `_handle_capture` already only
re-captures the mouse on a mouse-button press, never automatically, because the web build's pointer lock
API only grants capture inside a user gesture (a click), not from a script call alone. Closing the panel
therefore leaves the mouse released until the player's next click, exactly like the existing
click-to-capture path.

**Hackathon scope boundary:** this spec covers only the six existing quirks (vertex jitter, texture
warping, depth fog, post-process, colour banding, dithering) and the Master volume slider. Saving
settings to disk, gamepad input, localization, and any quirk beyond the six are out of scope (see Out of
Scope).

## Glossary

- **Quirk_Panel**: The new `Control`-derived overlay scene and script under `game/lost_souls/ui/` that
  lists the six Quirk_Row entries and the Volume_Slider, opened and closed by the Panel_Toggle_Action.
- **Panel_Toggle_Action**: The new Input Map action (default key Tab) that opens the Quirk_Panel when
  closed and closes it when open. Distinct from the existing `ui_cancel` (Esc) mouse-release action.
- **Quirk_Row**: One line of the Quirk_Panel for a single `PS1Settings` boolean, showing its name, its
  live ON/OFF state, and the one-line hardware-cause text for that quirk.
- **PS1Settings**: The existing addon resource (`game/addons/ps1_resurrect/ps1_settings.gd`) holding the
  six quirk booleans (`snap_enabled`, `affine_enabled`, `fog_enabled`, `post_enabled`, `quant_enabled`,
  `dither_enabled`) and `apply_to(viewport)`, consumed unchanged by this spec.
- **Settings_Changed signal**: A signal the Quirk_Panel subscribes to so it can refresh its six
  Quirk_Row states whenever any quirk boolean changes, whether the change came from a Quirk_Row click or
  from the existing key 1-6 handler in `day1_scene.gd`. Added to `PS1Settings` only if no equivalent
  signal already exists there (see Resolved Decisions).
- **Day1Scene**: The existing top-level scene controller (`game/lost_souls/level/day1_scene.gd`) that
  owns the single `PS1Settings` instance for Day 1 and already flips its booleans on keys 1-6 through
  `_flip_quirk`.
- **AudioManager**: The existing second autoload (`game/lost_souls/audio/audio_manager.gd`) exposing
  `set_master_volume(linear: float)` and `reset()`, consumed unchanged except where Requirement 4 calls
  for Day1Scene to re-apply a saved level after `reset()`.
- **Volume_Slider**: The Quirk_Panel's horizontal slider control for the Master volume, operating on a
  linear scale from 0.0 to 1.0 and calling `AudioManager.set_master_volume`.
- **Saved_Volume**: The linear Master volume value chosen by the player through the Volume_Slider,
  held by Day1Scene (see Resolved Decisions) so it survives a restart without a new autoload.
- **Pause_On_Open**: The requirement that the Player and the Stalker stop moving and reacting while the
  Quirk_Panel is open, implemented through `process_mode` (see Resolved Decisions), and reversed when the
  Quirk_Panel closes.
- **Hint_Line**: The one-line HUD text "Tab: PS1 settings" shown for a few seconds after Day 1 starts,
  driven by a `delta`-counted timer with no tween, so it is visible on the hackathon video.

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
6. IF the Panel_Toggle_Action is pressed WHILE the Day1Scene ending or catch sequence is active, THEN THE
   Quirk_Panel SHALL NOT open.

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
3. WHEN a Quirk_Row is clicked, THE Quirk_Panel SHALL flip the matching PS1Settings boolean and SHALL
   call `apply_to` (or `apply`, for the fog and snap/affine quirks that have no viewport-only field) so
   the change is visible within one rendered frame.
4. WHEN any of the six PS1Settings booleans changes through the existing key 1-6 handler in
   `day1_scene.gd`, THE Quirk_Panel SHALL update the matching Quirk_Row's ON/OFF indicator before the
   next time the Quirk_Panel is shown.
5. WHILE the Quirk_Panel is open, THE Quirk_Panel SHALL update a Quirk_Row's ON/OFF indicator within one
   rendered frame of that quirk's boolean changing by any means (a Quirk_Row click or a key 1-6 press).
6. THE Quirk_Panel SHALL NOT read or write any PS1Settings field other than the six quirk booleans and
   the fields `apply_to` or `apply` already touch.

### Requirement 4: Master volume slider and survival across restart

**User Story:** As a player, I want a volume slider in the same panel, so that I can set a comfortable
listening level, and I want that level to still be in effect if I get caught and the level restarts.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL display a Volume_Slider ranging linearly from 0.0 to 1.0.
2. WHEN the Quirk_Panel becomes visible, THE Volume_Slider SHALL show the current Saved_Volume.
3. WHEN the Volume_Slider's value changes, THE Quirk_Panel SHALL call
   `AudioManager.set_master_volume` with the new value and SHALL update the Saved_Volume to that value.
4. WHEN Day1Scene calls `AudioManager.reset()` AFTER a Saved_Volume has been set at least once (level
   start or the catch-restart path), THE Day1Scene SHALL call `AudioManager.set_master_volume` with the
   Saved_Volume immediately after that `reset()` call.
5. IF no Saved_Volume has been set yet (a fresh run before the player ever opens the Quirk_Panel), THEN
   THE Day1Scene SHALL leave the Master bus at the default level `AudioManager.reset()` already sets.
6. THE Saved_Volume SHALL be held in memory only, by Day1Scene or the Quirk_Panel, and SHALL NOT be
   written to disk, to `user://`, or over the network.

### Requirement 5: Hint line for the hackathon video

**User Story:** As a judge watching the submission video, I want an on-screen hint pointing at the
toggle key early in the clip, so that I know the effects panel exists without narration.

#### Acceptance Criteria

1. WHEN Day1Scene finishes mounting the level, THE Day1Hud SHALL show a Hint_Line reading
   "Tab: PS1 settings".
2. THE Hint_Line SHALL be driven by a `delta`-accumulated timer, with no `Tween` and no fade.
3. WHEN the Hint_Line's shown duration has elapsed, THE Day1Hud SHALL hide the Hint_Line.
4. IF the Panel_Toggle_Action is pressed WHILE the Hint_Line is visible, THEN THE Day1Hud SHALL hide the
   Hint_Line immediately, so the hint does not overlap the opened Quirk_Panel.

### Requirement 6: PS1-faithful presentation of the Quirk_Panel

**User Story:** As a player who cares about the retro aesthetic, I want the settings panel itself to look
like it belongs on a PS1, so that opening it does not break the mood the rest of the game sets.

#### Acceptance Criteria

1. THE Quirk_Panel SHALL be drawn on a `CanvasLayer` above the `PS1Viewport`, mirroring the existing
   `Day1Hud` layering, so its text renders at native window resolution rather than being downscaled to
   the internal render resolution.
2. THE Quirk_Panel SHALL use a low-resolution bitmap font for every label, matching the project's PS1
   presentation.
3. THE Quirk_Panel SHALL change no property with a `Tween` and SHALL use no smoothed or animated
   transition when it opens, closes, or updates a Quirk_Row.
4. THE Quirk_Panel's layout SHALL keep every Quirk_Row label and the Volume_Slider fully inside the
   letterboxed safe area that `PS1Viewport` presents at a 320x240 internal resolution, so the panel stays
   readable at the project's default internal resolution.

### Requirement 7: Addon independence

**User Story:** As the addon's maintainer, I want the PS1 Resurrect addon to stay usable by other
projects, so that adding a game-specific menu never creates a dependency from the addon back into the
game.

#### Acceptance Criteria

1. THE Quirk_Panel script and scene SHALL be located under `game/lost_souls/ui/`.
2. THE addon directory `game/addons/ps1_resurrect/` SHALL contain no reference to the Quirk_Panel, to
   Day1Scene, to Day1Hud, or to AudioManager.
3. IF the Settings_Changed signal does not already exist on PS1Settings, THEN THE Quirk_Panel's design
   SHALL add it to `game/addons/ps1_resurrect/ps1_settings.gd` as the only addon-side change this spec
   makes, emitted from the existing boolean setters.
4. THE Quirk_Panel SHALL reference PS1Settings and PS1Viewport only through the public members and
   methods those classes already expose (`apply`, `apply_to`, the six booleans, and the
   Settings_Changed signal added under Criterion 3).

## Out of Scope

- Saving any setting to disk, to `user://`, or over the network (globally out of scope per `security.md`).
- Any quirk other than the six named in Requirement 3 (vertex jitter, texture warping, depth fog,
  post-process, colour banding, dithering); no new addon quirk or shader value.
- Gamepad input for the Quirk_Panel; only the existing Input Map keyboard/mouse actions are used.
- Localization or any language other than English for the Quirk_Row labels and hardware-cause text.
- A new autoload. The Saved_Volume and panel state live on Day1Scene or the Quirk_Panel, never a third
  autoload.
- Changing the numeric tuning fields on PS1Settings (`fog_near`, `fog_far`, `internal_resolution`,
  `quant_levels`, `dither_strength`, `snap_resolution`); the panel only flips the six booleans.
- Any edit to `game/addons/ps1_resurrect/demo/` or its own separate key 1-6 handler; that demo is
  unrelated to Day 1 and stays as-is.
- Reopening the Quirk_Panel automatically after a restart; a restart always starts with the panel closed
  (matching a fresh Day1Scene `_ready()`).

## Open Questions

None. The scope, the Panel_Toggle_Action key, the pause mechanism, and the Saved_Volume location are
resolved below.

## Risks

1. **Web pointer lock requires a user gesture.** Programmatically re-capturing the mouse when the
   Quirk_Panel closes would silently fail in the web export, because the Pointer Lock API only grants
   capture inside a click/keydown handler in most browsers. This spec avoids the risk by reusing the
   existing click-to-capture path (`_handle_capture`) instead of calling `Input.mouse_mode` capture
   directly from the Quirk_Panel's close handling.
2. **`process_mode` pause ordering versus AudioManager.** `PROCESS_MODE_DISABLED` on the Player and the
   Stalker does not pause `AudioManager`, so ambience, drips, and the groan keep scheduling while the
   panel is open. This is accepted (see Resolved Decisions): only movement and AI pause, not the
   soundscape, so the player still hears the game while adjusting the Volume_Slider.
3. **Key 1-6 handler location.** The six-quirk toggle keys are currently handled twice: once in
   `day1_scene.gd` (`_flip_quirk`, used by Day 1) and once more, independently, in the addon's own
   `demo/ps1_post_demo.gd` and `demo/test_cube.gd` (used only by the addon's standalone demo scenes,
   never by Day 1). This spec adds the Settings_Changed signal only to `day1_scene.gd`'s existing path
   and the Quirk_Panel; the addon demos are untouched and keep working independently, per Requirement 7.

## Resolved Decisions

1. **Panel_Toggle_Action key (User-approved default):** Tab, not Esc, because Esc already releases the
   mouse in `day1_scene.gd`. A new Input Map action is added rather than hardcoding the key, per
   `tech.md`.
2. **Pause mechanism (Design):** `process_mode = PROCESS_MODE_DISABLED` on the Player and the Stalker
   while the panel is open, restored to each node's prior value on close, rather than `get_tree().paused`
   (which would also stop the Quirk_Panel's own UI unless every panel node were marked
   `PROCESS_MODE_ALWAYS`, and would stop `AudioManager`'s `_process` unless it too were exempted). Using
   per-node `process_mode` keeps the panel and the audio schedule running while only gameplay freezes.
3. **Saved_Volume location (Design, no new autoload):** held as a field on `Day1Scene`, the single scene
   controller that already owns the one `PS1Settings` instance and already calls
   `AudioManager.reset()`/`start()` in `_bind_audio()`. Not a new autoload; not stored on AudioManager
   itself, because the fix is "Day1Scene remembers the choice and reapplies it," matching the
   `docs/progress.md` note that named the quirk-toggle menu as the owner of the fix.
4. **Settings_Changed signal (Design, pending confirmation during design research):** `ps1_settings.gd`
   currently has property setters on `snap_resolution`, `fog_color`, `fog_near`, `fog_far`,
   `internal_resolution`, `quant_levels`, and `dither_strength`, but the six plain `@export var ...: bool`
   quirk fields have no setter and PS1Settings defines no signal today. The design phase adds one signal,
   `quirk_changed`, emitted from new setters on the six boolean fields, as the only change to the addon
   this spec makes (Requirement 7.3).
5. **Hint_Line duration (User-approved default):** 5 seconds, so it is visible within the first 30
   seconds of the hackathon video together with at least one Tab press.
6. **Quirk_Panel visuals (Design):** reuses the existing `Day1Hud`-style dark panel background
   (`StyleBoxFlat`, matching `ClueDisplay`'s look) and a bitmap font consistent with the project's PS1
   presentation, rather than introducing a new UI theme.
