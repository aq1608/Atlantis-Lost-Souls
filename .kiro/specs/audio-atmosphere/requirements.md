# Requirements Document

## Introduction

The `audio-atmosphere` feature is the **sound spec** of the Kiroween 2026 project *Atlantis: Lost Souls*. It gives the finished Day 1 level a soundscape: a deep-water ambience bed, dripping water in the corridors, random hull groans, and the heavy footsteps of the stalker.

**Why silence is the scare (for a beginner):** the project pillar is "atmosphere over action". Fear comes from fog, sound, and what the player cannot see. A horror game with constant noise gives the player nothing to listen for. Here the player is a ghost, so the player makes no sound at all. The ship is quiet except for water and metal, and the only footsteps in the whole game belong to something else. When the player hears a footstep, it is never their own, so it is a warning. The quiet between sounds is what makes each sound matter.

**Design decision (player is a ghost):** `product.md` says the player becomes "a soul (a ghost)". Therefore:
- The Player makes no footsteps. The existing `Player` `footstep` signal stays unused by audio, and `player.gd` is not modified. A very faint water or cloth swish is allowed but optional, is off by default, and when present is driven by the Player's velocity, never by the `footstep` signal.
- Per-surface footsteps are dropped entirely: no surface tagging of floors and no surface lookup. This deliberately replaces the schedule brief's "footsteps on each surface type". The brief already lists per-surface footsteps as the first cut, so dropping it is consistent with "small and finished beats big and broken".
- The stalker's footsteps are the only footsteps in the game: one heavy metal footstep set, played as a 3D positional sound from the stalker's position.
- In any player-facing text, and in docs and the write-up, the flashlight is called the "soul-light" (or "lantern"), because the battery represents the soul fading. This is a wording change only. Code names (`Flashlight`, `flashlight_toggle`) and mechanics do not change.

**Web audio constraint (background):** the single-threaded web export plays audio with "Sample" playback by default, and audio bus effects are not supported there. Therefore every effect (pitch-down, reverb, EQ) is baked into the `.ogg` files offline before they are added, and the buses are used only for volume and mute. Background reading:
- Godot audio streams: https://docs.godotengine.org/en/4.4/tutorials/audio/audio_streams.html
- Godot audio buses: https://docs.godotengine.org/en/4.4/tutorials/audio/audio_buses.html
- Web export progress report for 4.3: https://godotengine.org/article/progress-report-web-export-in-4-3/

**Builds on (five completed specs, consumed unchanged):** `ps1-renderer-core`, `ps1-post-process`, `first-person-controller`, `flashlight`, and `sunken-ship-day-1`. This spec is game-side only. It adds code and scenes under `game/lost_souls/` and tests under `game/tests/`. It does not touch `game/addons/ps1_resurrect/`, `player.gd`, or `flashlight.gd`. It reuses the pure-module pattern of `GameStateLogic` and `FlashlightMath`, and adds `AudioManager`, the second and last autoload allowed by steering.

**Boundary with the later `stalker-enemy` spec (25 to 28 Nov):** this spec builds only the positional footstep playback capability and a testable cadence-driven footstep path that a future stalker can drive. It is exercised against the existing inert `StalkerPlaceholder` `Marker3D` (about (38, 0, 1) in `Seg_Corridor_B`). It builds no stalker AI or movement.

**Assets were a manual step, already done by the user.** The repo now ships four CC0 `.ogg` files in `game/lost_souls/audio/` (`ambience_deep_water.ogg`, `drip_01.ogg`, `hull_groan_01.ogg`, `stalker_step_01.ogg`) and a `CREDITS.md` with one entry per file; every effect was baked in offline. No task acquires or creates these files; the tasks only import and verify them. As a robustness rule, the game must still run correctly, with a graceful no-op for that cue, whenever a cue file is missing. The candidate sources below are historical background only (no requirement depends on a specific file):
- Base ambience: Underwater Ambient Pad (https://opengameart.org/content/underwater-ambient-pad, OGG loop) or Aquaria (https://opengameart.org/content/aquaria, WAV, needs conversion).
- Drips: Loopable Dungeon Ambience (https://opengameart.org/content/loopable-dungeon-ambience).
- Hull groans: Ship groaning SFX (https://opengameart.org/node/170317).
- Stalker footsteps: Metal footsteps on concrete (https://opengameart.org/content/metal-footsteps-on-concrete), pitched down with reverb baked into the file offline.
- Small creaks: Kenney 50 RPG sound effects (https://opengameart.org/content/50-rpg-sound-effects).

Sources to avoid: the CC-BY "Dripping Water" (needs attribution), "Underwater Theme II" (licence dispute), Ambient Mixer mixes (CC Sampling Plus), and paid or unlicensed itch.io packs.

**Done when:** Day 1 plays with a looping deep-water bed that starts after the first user input, positioned drips in the corridors, irregular hull groans, and a testable positional stalker footstep capability; the Player is silent; AudioManager is idle until started and fully resets on every reload; the ambience and SFX buses fade out with the ending and are restored on restart; every cue degrades to silence when its file is missing; the scheduling and cadence math are pure functions proven by gdUnit4 property tests; and a headless smoke test loads the level and `AudioManager` with zero errors.

## Glossary

- **AudioManager**: The thin game-side autoload singleton added by this spec, registered in `project.godot`. It owns the buses, cue playback, every scheduling timer, and the ending fade, and delegates scheduling and cadence rules to AudioLogic. It is the second and last allowed autoload.
- **GameState**: The existing autoload from `sunken-ship-day-1`, consumed unchanged.
- **Idle_State**: The initial AudioManager state in which no timer is scheduled, no player is playing, and the buses sit at their Default_Bus_Volumes.
- **AudioLogic**: The pure, statically typed, static GDScript class (proposed `game/lost_souls/audio/audio_logic.gd`, `class_name AudioLogic`) that holds the interval and cadence rules. It mirrors `GameStateLogic` and `FlashlightMath`.
- **Cue_Slot**: A named sound slot (`ambience_deep_water`, `drip`, `hull_groan`, `stalker_step`) mapped to a file path under `game/lost_souls/audio/`. A slot whose file is missing is a Missing_Cue.
- **Cue_Registry**: The mapping from Cue_Slot name to stream file path, read by AudioManager.
- **Missing_Cue**: A Cue_Slot whose mapped path is empty, whose resource does not exist according to `ResourceLoader.exists(path)`, or whose stream is unset.
- **Ambience_Loop**: The deep-water base bed that plays continuously during Day 1 on the Ambience_Bus.
- **Drip_Emitter**: A passive `AudioStreamPlayer3D` placed in a Day 1 corridor and added to the group `drip_emitter`. It has no timer and no script of its own; AudioManager discovers it and triggers it.
- **Hull_Groan**: A one-shot `hull_groan` sound played at an irregular interval to suggest the ship under pressure.
- **Stalker_Step**: One heavy metal footstep played from the `stalker_step` cue as a 3D positional sound.
- **Footstep_Emitter**: A passive `AudioStreamPlayer3D` in the group `stalker_step_emitter`, placed under the Stalker_Placeholder so that it follows that node's position. It has no timer and no script of its own; AudioManager drives its Cadence.
- **Stalker_Speed**: The speed value held by AudioManager that sets the Cadence of the Footstep_Emitter. A future stalker sets it through an AudioManager setter.
- **Stalker_Placeholder**: The existing inert `StalkerPlaceholder` `Marker3D` in the Day 1 level. It carries no behavior.
- **Interval_Roll**: A float in [0, 1] drawn from a random number generator and passed to the pure interval function.
- **Cadence**: The time in seconds between consecutive Stalker_Steps, derived from the Stalker_Speed.
- **Bus_Layout**: The audio buses `Master`, `Ambience`, and `SFX`, created in code or in a bus layout resource.
- **Default_Bus_Volume**: The volume each bus has in the Idle_State. AudioManager records it when it creates the Bus_Layout.
- **Bus_Effect**: Any audio effect (reverb, EQ, compressor, or other) attached to a bus. This project uses none.
- **Baked_Effect**: A pitch change, reverb, or EQ applied offline to a `.ogg` file before the file is added to the repo.
- **Sample_Playback**: The default web-export playback mode for audio, which does not support Bus_Effects.
- **Master_Volume**: A linear volume value in [0, 1] applied to the `Master` bus, which the future quirk-toggle menu can set.
- **Positional_Player_Cap**: The maximum number of `AudioStreamPlayer3D` nodes alive in the Day 1 level at one time.
- **Audio_Unlock**: The first user input (click or key press) after which the web build is allowed to play audio.
- **Ending_Fade_Duration**: The constant `ENDING_FADE_SECONDS` in `game/lost_souls/ui/day1_hud.gd` (class `Day1Hud`), currently 3 s. It is the single source of truth for the "6 days remain" fade length and for the audio fade length.
- **Ending_Fade**: The fade of the "6 days remain" screen defined by `sunken-ship-day-1`.
- **Credits_File**: The file `game/lost_souls/audio/CREDITS.md` listing every third-party audio file with name, author, source URL, and licence.
- **Soul_Light**: The player-facing name for the Flashlight, used in all player-facing text, docs, and the write-up.

## Requirements

### Requirement 1: AudioManager is the thin second and last autoload

**User Story:** As a developer, I want one thin audio autoload, so that sound is reachable from any scene while the project stays within the two autoloads allowed by steering.

#### Acceptance Criteria

1. THE AudioManager SHALL be registered as an autoload in `project.godot` from the script `res://lost_souls/audio/audio_manager.gd`.
2. THE script `audio_manager.gd` SHALL declare no `class_name`, because a `class_name` equal to the autoload name fails with "Class hides an autoload singleton".
3. THE project SHALL contain exactly two autoloads, `GameState` and `AudioManager`, after this spec is complete.
4. THE AudioManager SHALL delegate interval, cadence, and cue-selection rules to AudioLogic rather than computing them inline.
5. THE AudioManager SHALL define every function in fewer than 40 lines of statically typed GDScript, with private members prefixed by an underscore.
6. THE AudioManager SHALL define no symbol inside `game/addons/ps1_resurrect/`, and THE addon SHALL reference no AudioManager symbol.

### Requirement 2: AudioManager lifecycle (idle, start, stop, reset)

**User Story:** As a developer, I want AudioManager to be idle until told to start and fully resettable, so that autoload state does not leak across scene reloads or test cases.

#### Acceptance Criteria

1. WHEN AudioManager's `_ready` runs, THE AudioManager SHALL create the Bus_Layout and enter the Idle_State, and SHALL start no timer, play no cue, and schedule no sound.
2. THE AudioManager SHALL expose `start()`, `stop()`, and `reset()` functions.
3. WHILE the AudioManager is in the Idle_State, THE AudioManager SHALL schedule no drip, no Hull_Groan, no ambience playback, and no Stalker_Step.
4. WHEN `start()` is called, THE AudioManager SHALL begin the Ambience_Loop, the drip scheduling for every Drip_Emitter found in the group `drip_emitter`, the Hull_Groan scheduling, and the Footstep_Emitter Cadence scheduling.
5. WHEN `stop()` is called, THE AudioManager SHALL cancel every drip, groan, and footstep timer immediately, and SHALL schedule no further sound until `start()` is called again.
6. WHEN `reset()` is called, THE AudioManager SHALL cancel every timer and any running fade tween, stop every player, clear the Stalker_Speed to 0, clear the once-per-slot warning record, and restore the `Master`, `Ambience`, and `SFX` buses to their Default_Bus_Volumes, returning to the Idle_State.
7. WHEN the Day 1 scene loads or reloads, THE Day1 scene SHALL call `AudioManager.reset()` and then `AudioManager.start()`.
8. WHEN `reset()` is called twice in a row, THE AudioManager SHALL end in the same Idle_State as after one call.
9. WHEN a smoke test case begins and ends, THE test SHALL call `AudioManager.reset()` in its setup and in its teardown.
10. WHEN the Day1_Ending has triggered, THE AudioManager SHALL schedule no drip, groan, ambience, or footstep timer until `reset()` and `start()` are called.

### Requirement 3: Named cue slots and graceful missing-file behavior

**User Story:** As a developer, I want named cue slots that tolerate missing files, so that the game runs and tests pass even when a cue file is missing.

#### Acceptance Criteria

1. THE Cue_Registry SHALL define the Cue_Slots `ambience_deep_water`, `drip`, `hull_groan`, and `stalker_step`, each mapped to an `.ogg` path under `game/lost_souls/audio/`.
2. THE spec SHALL create the folder `game/lost_souls/audio/` as part of the project structure.
3. WHEN a Cue_Slot is requested and `ResourceLoader.exists(path)` returns true for the mapped path, THE AudioManager SHALL call `load(path)` and play the stream on the bus assigned to that slot.
4. THE AudioManager SHALL call `ResourceLoader.exists(path)` before every `load(path)`, and SHALL NOT call `load()` on a path for which `ResourceLoader.exists(path)` returned false, because that logs an error.
5. THE AudioManager SHALL NOT use `FileAccess` to test whether a cue file exists, because an exported build remaps imported `.ogg` files and the source path does not exist on disk.
6. IF a requested Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL play nothing, raise no error, and not crash.
7. IF a requested Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL emit at most one warning per Cue_Slot until the next `reset()`.
8. IF a requested Cue_Slot name is not in the Cue_Registry, THEN THE AudioManager SHALL play nothing and emit at most one warning per unknown slot name until the next `reset()`, naming the unknown slot.
9. THE AudioManager SHALL load cue files only from `res://` paths, and SHALL NOT load any file from a `user://` path.
10. THE AudioManager SHALL make no network call.

### Requirement 4: Deep-water ambience loop

**User Story:** As a player, I want a constant deep-water bed, so that the ship feels submerged and the other sounds have something to stand out against.

#### Acceptance Criteria

1. WHEN Day 1 starts, THE Day1 scene SHALL call `AudioManager.start()`, which starts the Ambience_Loop.
2. WHILE the AudioManager is started and not stopped, THE AudioManager SHALL keep the Ambience_Loop playing on the `Ambience` bus.
3. THE Ambience_Loop SHALL loop seamlessly, with the loop mode enabled in the import settings of `ambience_deep_water.ogg`, with AudioManager setting the loop property in code as an intentional backup, and the loop point verified by ear.
4. WHEN `start()` is called while the Ambience_Loop is already playing, THE AudioManager SHALL leave the existing playback running and start no second instance.
5. IF the `ambience_deep_water` Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL keep Day 1 running silently with no error.
6. THE Day1 scene change SHALL be minimal and SHALL leave the existing interact and ending logic unaltered.

### Requirement 5: Positioned water drips

**User Story:** As a player, I want drips coming from specific places in the corridors, so that I can tell where I am and the ship feels wet and abandoned.

#### Acceptance Criteria

1. THE Day 1 level SHALL contain between 3 and 4 Drip_Emitters placed along the corridors of the Ship_Interior, each in the group `drip_emitter`.
2. THE level change SHALL add Drip_Emitter nodes to `day1_level.tscn` only, and SHALL make no change to geometry, collision, or materials.
3. THE Drip_Emitters SHALL have no timer and no script of their own.
4. WHILE the AudioManager is started and not stopped, THE AudioManager SHALL own one drip timer per discovered Drip_Emitter, play the `drip` cue on that emitter when its timer expires, and then set the timer to an interval from the AudioLogic interval function.
5. THE AudioManager SHALL give each Drip_Emitter its own Interval_Roll, such that two emitters do not drip in lockstep.
6. WHEN the Player is beyond the maximum audible distance of a Drip_Emitter, THE Drip_Emitter SHALL be inaudible, through the `AudioStreamPlayer3D` `max_distance` setting.
7. IF the `drip` Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL keep scheduling drip intervals and play nothing, with no error.
8. IF no node is in the group `drip_emitter`, THEN THE AudioManager SHALL schedule no drip and raise no error.

### Requirement 6: Random hull groans

**User Story:** As a player, I want occasional creaking and groaning from the ship, so that I feel the pressure of the water and never know when the next sound comes.

#### Acceptance Criteria

1. WHILE the AudioManager is started and not stopped, THE AudioManager SHALL play the `hull_groan` cue on the `SFX` bus at intervals drawn from the AudioLogic interval function.
2. THE hull-groan interval range SHALL be longer than the drip interval range, such that groans are rarer than drips.
3. WHEN a Hull_Groan is due, THE AudioManager SHALL start it only if no other Hull_Groan is still playing.
4. WHERE small one-shot creak or clank cues are added, THE AudioManager SHALL schedule them through the same interval function and count them within the Positional_Player_Cap.
5. IF the `hull_groan` Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL keep scheduling and play nothing, with no error.

### Requirement 7: Stalker footsteps as 3D positional playback

**User Story:** As a player, I want to hear heavy metal footsteps from the direction of the stalker, so that I get a warning I can act on.

#### Acceptance Criteria

1. THE Footstep_Emitter SHALL be a passive `AudioStreamPlayer3D` in the group `stalker_step_emitter` with no timer and no script of its own, placed under the Stalker_Placeholder.
2. THE AudioManager SHALL expose a Stalker_Speed setter that a future stalker can drive.
3. WHILE the AudioManager is started and not stopped, WHEN the Stalker_Speed is greater than 0, THE AudioManager SHALL play one Stalker_Step on the Footstep_Emitter every Cadence seconds, with Cadence taken from the AudioLogic cadence function.
4. WHILE the Stalker_Speed is 0, THE AudioManager SHALL play no Stalker_Step.
5. WHEN the position of the Footstep_Emitter changes, THE next Stalker_Step SHALL play from the new position.
6. THE AudioManager SHALL advance the Cadence timer with `delta` and read no hardcoded key.
7. WHILE the AudioManager is in the Idle_State or stopped, THE AudioManager SHALL play no Stalker_Step regardless of the Stalker_Speed.
8. THE Day 1 level SHALL make the Footstep_Emitter audible in the level through one demonstration mechanism chosen in the design (see Open decisions for design), and THE mechanism SHALL drive only the Stalker_Speed and the Stalker_Placeholder position.
9. THE Day 1 level SHALL contain exactly one Footstep_Emitter, counted within the Positional_Player_Cap.
10. IF the `stalker_step` Cue_Slot is a Missing_Cue, THEN THE AudioManager SHALL keep its Cadence timing and play nothing, with no error.
11. THE spec SHALL NOT add stalker AI, pathing, perception, movement, or light-reaction behavior to the Stalker_Placeholder or any other node.

### Requirement 8: The silent player

**User Story:** As a player who is a ghost, I want to move without any footstep sound, so that every footstep I hear is a threat.

#### Acceptance Criteria

1. THE spec SHALL add no footstep audio for the Player.
2. THE spec SHALL leave the `footstep` signal on `Player` unconnected to any audio code.
3. THE spec SHALL NOT modify `player.gd` or `flashlight.gd`.
4. THE spec SHALL add no surface tagging of floors and no surface lookup, so per-surface footsteps are dropped.
5. THE optional Player swish SHALL be off by default, and THE swish SHALL be added only if the user requests it.
6. WHERE the optional Player swish is added, THE swish SHALL be driven by the Player's velocity (for example `CharacterBody3D.velocity`) read by AudioManager or the scene, SHALL NOT use the Player's `footstep` signal, SHALL play on the `SFX` bus at a volume below every other cue, and SHALL be driven without modifying `player.gd`.
7. THE docs and any player-facing text SHALL call the flashlight the Soul_Light (or "lantern"), and no code name or mechanic SHALL be renamed.

### Requirement 9: Pure scheduling and cadence math

**User Story:** As a developer who relies on tests, I want the timing rules as pure functions, so that gdUnit4 proves them before any scene uses them.

#### Acceptance Criteria

1. THE AudioLogic SHALL provide `next_interval(min_s: float, max_s: float, roll: float) -> float` as a pure static function.
2. WHEN `min_s` is at most `max_s`, THE `next_interval` function SHALL return a value from `min_s` to `max_s` inclusive that does not decrease as `roll` increases, returning `min_s` for roll 0 and `max_s` for roll 1.
3. IF `roll` is outside [0, 1], THEN THE `next_interval` function SHALL clamp `roll` to [0, 1] before use.
4. WHEN `min_s` equals `max_s`, THE `next_interval` function SHALL return `min_s` for every roll.
5. IF `min_s` is greater than `max_s`, THEN THE `next_interval` function SHALL swap the two bounds and return a value within the swapped range.
6. THE AudioLogic SHALL provide `step_interval(speed: float, stride_m: float, min_s: float, max_s: float) -> float` as a pure static function, returning the Cadence in seconds.
7. WHEN `speed` is at most 0, THE `step_interval` function SHALL return `0.0`, meaning no steps.
8. WHEN `stride_m` is at most 0, THE `step_interval` function SHALL return `0.0`, meaning no steps, the same as for `speed` at most 0.
9. WHEN `speed` is greater than 0 and `stride_m` is greater than 0, THE `step_interval` function SHALL return a value from `min_s` to `max_s` inclusive that does not increase as `speed` increases.
10. THE AudioLogic functions SHALL read only their parameters, depend on no scene node, Input Map, autoload, clock, or random state, and return identical outputs for identical inputs.
11. THE AudioLogic functions SHALL each be fewer than 40 lines of statically typed GDScript.
12. WHERE the design needs distance-based ducking, THE AudioLogic SHALL provide it as a pure function with its own truth-table test.

### Requirement 10: gdUnit4 tests for the pure math

**User Story:** As a developer, I want real properties tested, so that the timing rules are proven rather than restated.

#### Acceptance Criteria

1. THE test suite SHALL include a gdUnit4 property test of `next_interval`, using fuzzers with a fixed seed of 42 and at least 500 iterations per property.
2. THE `next_interval` test SHALL assert these properties without recomputing the formula:
   1. Bounded: for any bounds and any roll, the result lies within the (swapped if needed) bounds.
   2. Monotonic: for any bounds and any two rolls `a <= b`, `next_interval(.., a) <= next_interval(.., b)`.
   3. Deterministic: for any inputs, two calls return identical values.
   4. Degenerate: for any `min_s == max_s`, the result equals that value.
   5. Swap symmetry: for any bounds, `next_interval(a, b, r)` equals `next_interval(b, a, r)`.
3. THE test suite SHALL include a gdUnit4 property test of `step_interval`, using a fixed seed of 42 and at least 500 iterations per property.
4. THE `step_interval` test SHALL assert these properties without recomputing the formula:
   1. Bounded: for any speed greater than 0 and any stride greater than 0, the result lies within `min_s` to `max_s`.
   2. Zero speed: for any speed at most 0, the result is `0.0`.
   3. Zero stride: for any `stride_m` at most 0, the result is `0.0`.
   4. Monotonic: for any speeds `0 < a <= b` and any stride greater than 0, `step_interval(a, ..) >= step_interval(b, ..)`.
5. THE test suite SHALL include a truth-table test of `step_interval` and `next_interval` with concrete cases: speed 0, a negative speed, `stride_m` 0, a negative `stride_m`, a speed at the lower clamp, a speed at the upper clamp, roll 0, roll 1, and equal bounds.
6. THE tests SHALL be written and passing before any scene uses these functions.
7. THE tests SHALL live under `game/tests/` and define no symbol inside `game/addons/ps1_resurrect/`.

### Requirement 11: Ending fade and restart

**User Story:** As a player, I want the sound to fade as Day 1 ends and to return cleanly on restart, so that the "6 days remain" screen lands in near silence and a new run is never silent.

#### Acceptance Criteria

1. WHEN the Day1_Ending triggers, THE AudioManager SHALL call `stop()` behavior, cancelling all drip, groan, and footstep timers, and SHALL fade the `Ambience` and `SFX` buses, and not the `Master` bus, from their current volume to silent.
2. THE audio fade duration SHALL be the Ending_Fade_Duration, referenced by the name `Day1Hud.ENDING_FADE_SECONDS`, and THE spec SHALL NOT duplicate its numeric value anywhere in audio code.
3. THE constant `ENDING_FADE_SECONDS` in `day1_hud.gd` SHALL be the single source of truth for the fade length of both the HUD and the audio.
4. THE ending hook in the Day1 scene SHALL be a single call to AudioManager and SHALL leave the existing ending-gate logic unaltered.
5. WHEN the Day1 scene is restarted after the ending, THE Day1 scene SHALL call `AudioManager.reset()` and then `AudioManager.start()`, restoring the `Ambience` and `SFX` buses to their Default_Bus_Volumes and restarting the Ambience_Loop from the beginning.
6. WHEN the Day1 scene is restarted, THE AudioManager SHALL leave no faded or half-faded player alive, so that every player begins the new run from a freshly started state.
7. WHEN Enter is pressed while the ending fade is still running, THE Day1 scene SHALL restart at once, because the ending sets `_ended` immediately and the existing restart is allowed while `_ended` is set.
8. WHEN `reset()` runs during an ending fade, THE AudioManager SHALL cancel the fade tween and restore both buses to their Default_Bus_Volumes, such that the new run is not silent.
9. IF the Ambience_Loop is a Missing_Cue, THEN THE ending fade SHALL complete with no error.

### Requirement 12: Web audio, mixer rules, and the player cap

**User Story:** As a judge playing in the browser, I want the sound to work after my first click without lag, so that the game feels right in one click.

#### Acceptance Criteria

1. THE AudioManager SHALL begin audible playback only after the Audio_Unlock in the web build, either by deferring playback until the first user input or by starting the players and tolerating the browser holding them until then.
2. IF a cue is requested before the Audio_Unlock, THEN THE AudioManager SHALL raise no error.
3. THE Day 1 level SHALL keep the number of `AudioStreamPlayer3D` nodes at or below a Positional_Player_Cap of 6, covering the Drip_Emitters, the Footstep_Emitter, and any optional creak or swish player.
4. THE AudioManager SHALL run in the single-threaded web export, with Sample_Playback, without server threading headers.
5. THE project SHALL configure no Bus_Effect (no reverb, EQ, compressor, or other effect) on any bus, because audio bus effects are not supported under Sample_Playback in the web export.
6. THE AudioManager SHALL use the buses only for volume and mute.
7. WHERE a cue needs a pitch-down, reverb, or other effect, THE effect SHALL be a Baked_Effect applied to the `.ogg` file before the file is added to the repo.
8. THE AudioManager SHALL create the Bus_Layout (`Master`, `Ambience`, `SFX`) in code or from a bus layout resource, and creating it twice SHALL NOT duplicate any bus.
9. THE AudioManager SHALL expose a Master_Volume setter that clamps its input to [0, 1] and applies it to the `Master` bus, for use by the future quirk-toggle menu.

### Requirement 13: Assets, credits, and consuming the specs unchanged

**User Story:** As the project owner, I want audio files added only after I confirm their licences, so that the submission is clean and fully disclosed.

#### Acceptance Criteria

1. THE spec SHALL treat acquiring the audio files as a manual, user-confirmed step that the user has already completed, and SHALL include no coding task that acquires or creates an audio file or the Credits_File.
2. THE manual step SHALL have included baking every pitch-down, reverb, or other effect into the file offline before the file was added.
3. THE project SHALL store only `.ogg` audio files, with any WAV source converted to `.ogg` before it is added.
4. THE user SHALL confirm each file's licence before the file is added to the repo, with CC0 sources preferred.
5. WHEN a third-party audio file is added, THE Credits_File and `docs/kiro-usage.md` SHALL list its name, author, source URL, and licence.
6. THE repo SHALL contain no API key, token, or network call for audio.
7. THE spec SHALL add all new code and scenes under `game/lost_souls/` and `game/tests/`, and SHALL create or modify no file under `game/addons/ps1_resurrect/`.
8. THE spec SHALL change `day1_level.tscn` only by adding audio nodes, and SHALL change `day1_scene.gd` only by the minimal reset, start, and ending hooks.
9. THE game SHALL read all input through the Input Map and no hardcoded key.

### Requirement 14: Verification of wiring

**User Story:** As a developer, I want the scene wiring checked automatically and by ear, so that the parts the property tests cannot reach are still verified.

#### Acceptance Criteria

1. THE headless smoke test SHALL load the Day 1 level and the AudioManager autoload and report zero script or load errors with the four shipped audio files present.
2. THE headless smoke test SHALL assert the project has exactly the two autoloads `GameState` and `AudioManager`.
3. THE headless smoke test SHALL assert the Day 1 level contains no more than the Positional_Player_Cap of `AudioStreamPlayer3D` nodes.
4. THE headless smoke test SHALL assert that requesting each of the four Cue_Slots with its shipped file present raises no error and returns a usable stream, and that requesting a nonexistent cue path or an unknown slot name returns no stream, raises no error, and records one warning.
5. THE headless smoke test SHALL assert that AudioManager schedules nothing before `start()` and after `stop()`, and that `reset()` returns it to the Idle_State with the buses at their Default_Bus_Volumes.
6. THE headless smoke test SHALL assert that, with the Stalker_Speed at 0, no Stalker_Step is scheduled, and that, with the Stalker_Speed greater than 0 after `start()`, a Stalker_Step is scheduled.
7. THE manual eye-and-ear check SHALL verify seamless looping, drip positioning, groan irregularity, the stalker footstep direction, the ending fade, the restart with Enter during the fade, and web playback after the first click.
8. THE verification map SHALL be: Requirements 9 and 10 by gdUnit4 property and truth-table tests; Requirements 1, 2, 3, 12.3, and 14 by headless smoke test; Requirements 4, 5, 6, 7.8, 11, and 12.1 by manual eye-and-ear check; Requirement 8 (player silence) and Requirement 13 (assets and credits) by code review and grep, verifying that `player.gd` and `flashlight.gd` are unchanged, that no connection to the `footstep` signal exists, that no Bus_Effect is configured in the Bus_Layout or any bus layout resource, that no `FileAccess` call tests a cue path, and that `CREDITS.md` lists every file under `game/lost_souls/audio/`.

## Out of Scope

- Stalker AI, pathing, movement, perception, and the "vanishes when lit" behavior (the later `stalker-enemy` spec).
- Per-surface footsteps and surface tagging.
- Player footsteps (the player is a ghost).
- Audio bus effects of any kind (reverb, EQ, compressor); effects are baked into files offline.
- Music and voice acting.
- The quirk-toggle menu UI (only the Master_Volume setter is provided).
- The outside seabed map and Days 2 to 7.
- Any change to `game/addons/ps1_resurrect/`, `player.gd`, or `flashlight.gd`.

## Open decisions for design

- Whether the Player gets the faint swish (default: no; if yes, velocity-driven per Requirement 8.6).
- Interval ranges for drips and groans, the stride length, and the Cadence bounds.
- Whether the ambience ducks when the stalker is near (which would need the optional distance-ducking function).
- Whether drip rolls come from one seeded `RandomNumberGenerator` in AudioManager or one per emitter held by AudioManager.
- Whether buses are created in code or from a bus layout resource.
- How the Footstep_Emitter is made audible in the level. This is the user's call, and the design will implement whichever the user chooses: (a) a timed demo in the level, or (b) a one-time scripted footstep moment, where steps play from the `StalkerPlaceholder` position when the Player first enters the Atrium.
