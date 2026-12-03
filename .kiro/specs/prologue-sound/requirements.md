# Requirements Document

## Introduction

The `prologue-sound` feature gives the prologue of *Atlantis: Lost Souls* its own soundscape, plus rain and one lightning flash in the sinking shot. Today the prologue is silent except for one hull groan, because the Day 1 audio (`AudioManager.start()`) begins on the title click and the Day 1 beds play under the prologue. After this spec the prologue has its own sounds (sea waves, rain, a ship horn, thunder, the hull groan, and an underwater drone), and the Day 1 audio starts only when the corridor appears.

**Builds on (consumed, with the edits listed in the design):** `prologue` (`Prologue`, `PrologueInfo`, `SinkingShot`, `SinkingMath`, the Day1Scene wiring), `audio-atmosphere` (`AudioManager`, `AudioLogic`, `default_bus_layout.tres`, `CREDITS.md`), `stalker-enemy` and `web-export-and-addon-release`. The addon `game/addons/ps1_resurrect/` is not touched.

**Why the Day 1 audio moves (background):** the player is a soul who wakes in the corridor. The Day 1 bed (deep water, drips, groans) belongs to the corridor, so it must not play under the title, the shot or the text. It starts at the corridor reveal, which is the moment the black text screen clears at the DAY 1 fade (prologue clock 28 s), or at a skip.

**Web audio constraint (background):** the single-threaded web export plays audio with Sample playback and does not support audio bus effects. Every effect (low-pass, fades, crossfaded loops) is therefore baked into the `.ogg` files offline. The buses are used for volume only, and this spec changes no bus and adds no bus effect at run time. The first user gesture in the browser is the title click. The prologue players start on that click, so the browser unlock is satisfied.

**Timeline (prologue clock, seconds since the title click; the shot is 0 to 12 s, the text is 12 to 29 s):**

| Time | Event |
|---|---|
| 0.0 | Waves and rain loops fade in over 0.5 s |
| 0.3 | The ship horn plays once (first blast only, about 4.5 s long) |
| 4.0 | The thunder file starts, so its crack lands at 5.0 s |
| 5.0 | `FAST_ROLL_START_S`: the lightning flash, the thunder crack, the existing hull groan (`GROAN_S`) and the existing deck-light flicker (`FLICKER_START_S`) |
| 8.5 | `UNDERWATER_S`: rain visuals stop, waves and rain fade out over 0.3 s, the underwater drone fades in over 1.0 s |
| 12.0 | The text stage begins; the drone continues at a lower level |
| 28.0 | `DAY_START_S` in text time (16 s) plus 12 s: the drone is silent; the corridor reveal; `AudioManager.start()` is called here and only here |

**Source files (not committed; they exist locally in `audio_src/prologue/`):**

| Source file | Work and author | Licence | Output |
|---|---|---|---|
| `VistulaShort.mp3` | Sea waves, RandomMind, https://opengameart.org/content/sea-and-river-wave-sounds | CC0 | `prologue_waves.ogg` |
| `thunder_very_close_rain_01.wav` | "Thunder, Very Close, Rain, 01", InspectorJ (www.jshaven.com), https://opengameart.org/content/thunder-very-close-rain-01 | CC-BY 3.0 | `prologue_rain.ogg` and `prologue_thunder.ogg` |
| `drone53.wav` | Droning sound effects, bretbernhoft, https://opengameart.org/content/droning-sound-effects | CC0 | `prologue_underwater.ogg` |
| `352374_kinoton_cruise_ship_horn_3x_hq.mp3` | "Cruise Ship Horn, 3x", Kinoton, https://freesound.org/people/Kinoton/sounds/352374/ (Freesound HQ preview) | CC0 | `prologue_horn.ogg` |

**Done when:** the prologue plays its own sounds on the timeline above; rain streaks fall in the shot until `UNDERWATER_S`; one lightning flash (at most two rising edges) lights the sky and fog at 5.0 s; a skip stops every prologue sound at once; `AudioManager` is idle during the title, the shot and the text and starts at the corridor reveal; the five new `.ogg` files are processed reproducibly, credited, imported with the right loop flags and covered by tests; the web build is re-exported and the new browser checks are recorded as NOT VERIFIED until the user runs them.

**Change request (task 14, see Requirements 15 to 21):** the opening shot becomes a 20 s sequence: a 6 s first-person deck shot, a hard cut, a lightning strike at 7.5 s and an upright sinking from 8.0 s to 16.0 s, with no roll. The sound timeline, the thunder gain, a short duck and one text line change with it. The numbers in Requirements 3, 8, 9 and 14.5 and in the Done-when text above are kept as history and are superseded where they differ.

**Change request 2 (task 15, see Requirements 22 to 28):** a Chrome check of commit `1a2d75e` led to four changes. The thunder gets a +6.0 dB gain, level 1.0, a 6.0 dB duck and a louder offline file. The rain sound stays at the deck level until the rain picture ends. The sea gets rougher while the ship goes down (picture, plus one new loop file `prologue_surf.ogg`). The underwater shot fades to black from 18.0 s to 19.5 s, before the text at 20.0 s. The numbers of Requirements 19.3 to 19.5, 19.8 and 17 (sea amplitude) are superseded where they differ.

**Change request 3 (task 16, see Requirements 29 to 36):** a Chrome check of commit `e55eefd` found the sea still far too calm from 8 s to 16 s: a flat plane with the ship sliding into it. The exterior shot gets big swells on a view-aligned grid, a wavy horizon, a height tint, three breaking waves that wash over the ship, spray up the hull, and a last crest that closes over her before `UNDERWATER_S`. The triangles come from parts the camera does not see or barely sees, and the total stays at or below 800. The deck shot and the sound are unchanged. The numbers of Requirements 20.25, 20.26 (cliffs and village counts), 25.1 to 25.3 and 25.8 (sea amplitude, crest, the 792 total) are superseded where they differ.

## Glossary

- **PrologueSound**: The new pure, statically typed GDScript class `game/lost_souls/audio/prologue_sound.gd` (`class_name PrologueSound`, `extends RefCounted`). It holds the cue times and the function `levels(t)`. It reads no scene and plays nothing.
- **PrologueAudio**: The new `Node` script `game/lost_souls/audio/prologue_audio.gd` (`class_name PrologueAudio`), owned by the Prologue overlay. It owns the prologue `AudioStreamPlayer` nodes and applies `PrologueSound.levels(t)` to them.
- **Prologue**: The existing overlay `game/lost_souls/ui/prologue.gd` (`class_name Prologue`) that owns the stage machine and the prologue clock.
- **Prologue_Clock**: The seconds accumulated by `Prologue.advance(delta)` since the title click (`Prologue.elapsed()`).
- **Title_Click**: The first left click on the title screen, which calls `Prologue.begin()`.
- **Corridor_Reveal**: The moment `Day1Scene._show_corridor()` shows the corridor viewport again. It runs when the Prologue emits `reveal_started` (Prologue_Clock 28 s) or, on a skip or a finish, from `finished`.
- **Day1_Audio**: The soundscape of `AudioManager` (ambience bed, drips, groans, stalker steps), started by `AudioManager.start()`.
- **Cue**: One named prologue sound: `waves`, `rain`, `horn`, `thunder`, `groan`, `drone`.
- **Level**: A linear gain from 0.0 to 1.0 for one Cue, returned by `PrologueSound.levels(t)` for the Prologue_Clock `t`.
- **Loop_Cue**: A Cue that plays as a seamless loop: `waves`, `rain`, `drone`.
- **One_Shot_Cue**: A Cue that plays once when the Prologue_Clock crosses its start time: `horn`, `thunder`, `groan`.
- **Processing_Script**: The new committed script `tools/audio/process_prologue_audio.py`, which turns the source files into the five `.ogg` files.
- **Source_Files**: The four files in `audio_src/prologue/`. They are listed in `.gitignore` and never committed.
- **Prologue_Files**: The five `.ogg` files `prologue_waves.ogg`, `prologue_rain.ogg`, `prologue_thunder.ogg`, `prologue_horn.ogg` and `prologue_underwater.ogg` in `game/lost_souls/audio/`.
- **Day1_Reference_Level**: The loudness of the existing Day 1 files, measured by the Processing_Script: RMS of the mono downmix of `ambience_deep_water.ogg` (about -20.1 dBFS, peak about -6.4 dBFS) for loops, and peak of `hull_groan_01.ogg` and `drip_01.ogg` (about -3.3 dBFS) for one-shots.
- **Lightning_Envelope**: The pure function `SinkingMath.lightning(t)`, a brightness factor from 0.0 to 1.0 for the Prologue_Clock `t`.
- **Flash**: One rising edge of the Lightning_Envelope: a step from 0.0 up to a value above 0.05.
- **Rain_Layer**: The new `CanvasLayer` script `game/lost_souls/level/rain_layer.gd` (`class_name RainLayer`) with one shader `ColorRect`, a child of the SinkingShot inside the shot's `SubViewport`.
- **Rain_Strength**: The pure function `SinkingMath.rain_strength(t)` from 0.0 to 1.0.
- **Deck_Flicker**: The existing `SinkingMath.deck_light(deck, t)` square-wave flicker of the window materials from `FLICKER_START_S`.
- **SinkingShot**: The existing 3D shot `game/lost_souls/level/sinking_shot.gd` with a cap of 800 triangles.
- **Triangle_Cap**: `SinkingMath.MAX_TRIANGLES` (800). The shot is full at 800, so rain adds no 3D triangle.
- **Web_Budget**: Total `build/web/` 50 MB, `index.pck` 8 MB, zip 15 MB (the zip budget is provisional).
- **Orchestrator**: The agent or person that runs `tools/publish_web.ps1` from a clean tree and owns the `gh-pages` branch.
- **Shot_Clock**: The prologue clock in seconds while the stage is SINKING, from 0.0 to `PrologueInfo.SINKING_S` (20.0 after task 14). The two shots share it.
- **Deck_Shot**: The new first-person scene `game/lost_souls/level/deck_shot.tscn` with the script `deck_shot.gd` (`class_name DeckShot`, `extends Node3D`). It is shown from 0.0 s to `CUT_S` (6.0 s).
- **DeckMath**: The new pure class `game/lost_souls/level/deck_math.gd` (`class_name DeckMath`, `extends RefCounted`) with the deck waves, the Water_Sheets, the Spray, the camera sway and the deck fog as functions of the Shot_Clock.
- **Exterior_Shot**: The existing `SinkingShot` scene, shown from `CUT_S` on. It keeps the name SinkingShot in code.
- **Cut**: The hard cut from the Deck_Shot to the Exterior_Shot at `CUT_S`. The Prologue emits the new signal `cut` once.
- **Strike**: The lightning strike on the funnel at `STRIKE_S` (7.5 s), the moment of the Flash, the Bolt and the thunder crack.
- **Bolt**: Two thin `QuadMesh` strips in the Exterior_Shot, shown only while `lightning(t)` is at or above `BOLT_VISIBLE_MIN` (0.5).
- **Water_Sheet**: One of four flat quads on the deck whose size, height and tint follow `DeckMath` and grow over 0.0 s to 6.0 s.
- **Sheet_Coverage**: The sum over the four Water_Sheets of extent times length, divided by four times the deck area (24 m by 6 m).
- **Spray**: One of eight small quads along the rail, whose scale follows `DeckMath.spray_scale(i, t)` and is limited by `spray_envelope(t)`.
- **Sea_Material**: The inline sea shader of `SinkingShot.SEA_SHADER_CODE`, used by both shots (the wave amplitude is a uniform).
- **Upright_Sinking**: The motion of the ship from `SINK_START_S` to `SETTLE_S`: straight down, a bow-down pitch of at most 4 degrees, and no roll, list or capsize.
- **Hull_Top**: `SinkingMath.hull_top_y(t)`, the highest world height of the eight corners of the ship's bounding box. It crosses `SURFACE_Y` near 15.8 s.
- **Duck_Gain**: The pure multiplier `PrologueSound.duck_gain(t)` applied to the waves and the rain around the thunder crack (minus 3.0 dB from 7.4 s to 9.0 s).
- **Mix_Peak**: The worst-case sample peak of the whole prologue mix, in dBFS, measured offline by `tools/audio/mix_prologue.py` from the decoded Prologue_Files and the game levels (`PrologueSound.levels(t)`, `PrologueSound.base_db(cue)`), over the loop start phases. Stored as `PrologueSound.MIX_PEAK_DBFS`. It replaces the earlier Peak_Bound (a sum of file peaks that assumed every peak coincides).
- **Thunder_Ceiling**: The peak the thunder Prologue_File is processed to, minus 10.5 dBFS. With `THUNDER_GAIN_DB` 6.0 the thunder is played at a peak of minus 4.5 dBFS. The design derives it from the Peak_Bound at 7.5 s.
- **Surf**: The new Loop_Cue `surf` from `prologue_surf.ogg`, a rougher, bass-heavy wave layer that fades in over the sinking (8.0 s to 16.0 s).
- **Rain_Fade**: The fall of `SinkingMath.rain_strength(t)` from 1.0 to 0.0 over `RAIN_FADE_OUT_S` (0.3 s) that ends at `UNDERWATER_S`. The rain picture and the rain Level share it.
- **Whitecap**: A white fragment on the sea where the wave value is at or above `SinkingMath.cap_threshold(t)`, drawn by the sea shader.
- **Sea_Mesh_Height**: `SinkingMath.sea_mesh_height(x, z, t)`, the height of the drawn sea plane at a point. The plane has 6 by 6 cells, so it is the linear interpolation of the wave heights at the grid nodes.
- **Fade_Black**: The black `ColorRect` above the shot viewport whose alpha is `PrologueInfo.fade_alpha(t)`.
- **Exterior_Sea_Shader**: The new inline shader string of the Exterior_Shot sea, built by `SinkingShot.exterior_sea_code()` from a template and the `SinkingMath` grid constants. `SinkingShot.SEA_SHADER_CODE` stays as the Deck_Shot sea shader and is not changed.
- **View_Axis**: The horizontal unit vector `SinkingMath.VIEW_AXIS` (0.7071, 0.7071) from the ship toward the exterior camera. `a` is the distance along it (positive toward the camera) and `c` is the distance across it (`SinkingMath.CROSS_AXIS`).
- **Sea_Grid**: The drawn exterior sea: one `PlaneMesh` of 14 by 6 cells whose vertices the Exterior_Sea_Shader moves to the nodes `SinkingMath.SEA_A_NODES` (15 values of `a`) and `SinkingMath.SEA_C_NODES` (7 values of `c`). The cells are about 6 m long near the ship and up to 120 m far away.
- **Swell**: The rolling wave of the exterior sea, `SinkingMath.wave_height(x, z, t)` without the Breakers and the Final_Surge. Its amplitude is `SinkingMath.wave_amplitude(t)`.
- **Sea_Mesh_Height (task 16)**: `SinkingMath.sea_mesh_height(x, z, t)`, the height of the drawn Sea_Grid: the node heights (Swell, Breakers and Final_Surge) interpolated linearly over the two triangles of each cell, split along the cell diagonal of the `PlaneMesh` index order. It replaces the 6 by 6 cell definition of Sea_Mesh_Height.
- **Horizon_Waviness**: The peak-to-peak value of `sea_mesh_height` over 129 points evenly spaced on the horizontal segment that lies `SinkingMath.HORIZON_SAMPLE_M` (150 m) from `camera_pose(t).position` along the horizontal view direction, perpendicular to it, and as wide as the horizontal field of view (half-width 150 m x tan(30 degrees) x 4/3).
- **Sea_Tint**: `SinkingMath.sea_tint(h, t)`, a factor from 0.0 (trough) to 1.0 (crest) for a sea height `h`; the Exterior_Sea_Shader mixes the trough colour and the crest colour by it per vertex.
- **Breaker**: One of three breaking waves, index 0 to 2, crossing the ship along the View_Axis toward the camera. Its hit time `SinkingMath.BREAK_HIT_S[k]` (10.5, 12.5, 14.5 s) is the moment its crest line crosses the ship axis (`a` = 0.0). It is drawn as `SinkingMath.BREAKER_QUADS` (6) quads: three along the crest, each with a face quad and a lip quad.
- **Wash**: Two flat foam quads per Breaker that trail behind its crest and lie on the drawn sea or on the main deck, whichever is higher.
- **Hull_Spray**: `SinkingMath.SPRAY_BURST_COUNT` (6) billboard quads that rise up the camera side of the hull for `SPRAY_LIFE_S` after each Breaker hit.
- **Final_Surge**: The hump of water `SinkingMath.surge_height(r, t)` that rises around the ship from `SURGE_START_S` (14.6 s) and closes over her.
- **Foam_Shader**: The new inline shader string `SinkingShot.FOAM_SHADER_CODE` of every white-water mesh of the Exterior_Shot (Breakers, Wash, Hull_Spray and the five foam quads). It draws opaque white cells of `SinkingMath.FOAM_CELL_M` (0.25 m) and discards the rest, with no alpha gradient.
- **Sight_Clearance**: `max(sea_mesh_height(q.x, q.z, t) - q.y)` over 160 evenly spaced points `q` on the open segment from `camera_pose(t).position` to a point `P`. `P` is hidden at `t` when the Sight_Clearance is 0.0 or more.
- **Lower_Half_Point**: The point with the `x` and `z` of `ship_transform(t) * (0.0, TOP_DECK_LOCAL_Y_M, SHIP_BEAM_M / 2)` and half of its height above `SURFACE_Y` (0.0 when it is below): the middle of the part of the ship that stands above the mean sea, on the camera side.
- **Hull_Top_Corners**: The four upper corners `ship_transform(t) * (sx * SHIP_HALF_LENGTH_M, SHIP_EXTENT_M, sz * SHIP_BEAM_M / 2)` of the ship's bounding box, `sx` and `sz` in {-1, 1}. The highest of them is `hull_top_y(t)`.
- **Sample_Clock**: The times `SINK_START_S + n / 30` s for whole `n`, the 30 samples per second at which the hiding and the camera clearance are measured.
- **Deck_Fixture**: `game/tests/fixtures/deck_shot_e55eefd.json`, the Deck_Shot camera transform, sea uniforms and sheet, spray and foam transforms at 0.0 s to 6.0 s every 0.25 s, recorded from commit `e55eefd` before any task 16 change, plus `game/tests/fixtures/sea_shader_e55eefd.txt`, the text of `SEA_SHADER_CODE` at that commit.
- **Exterior_Budget**: `SinkingShot.triangle_total()`, the sum over every mesh node of the Exterior_Shot whatever its visibility, at or below `MAX_TRIANGLES` (800). It is a total of all nodes, not a budget per phase of the shot.

## Requirements

### Requirement 1: Offline processing of the five sound files

**User Story:** As a developer, I want the five sound files produced by one committed script, so that the audio is reproducible and every effect is baked in for the web build.

#### Acceptance Criteria

1. THE Processing_Script SHALL be committed at `tools/audio/process_prologue_audio.py`, because it contains no secret, and THE Source_Files SHALL NOT be committed.
2. THE Processing_Script SHALL read the four Source_Files from a folder given by a `--src` argument (default `audio_src/prologue`) and SHALL write the five Prologue_Files into `game/lost_souls/audio/`.
3. THE Processing_Script SHALL write each Prologue_File as mono, 44100 Hz, Ogg Vorbis (soundfile format `OGG`, subtype `VORBIS`).
4. THE Processing_Script SHALL produce `prologue_waves.ogg` as a seamless loop of 10.0 s from `VistulaShort.mp3`, with an equal-power crossfade at the loop point.
5. THE Processing_Script SHALL produce `prologue_rain.ogg` as a seamless loop of 3.0 s from the rain-only tail of `thunder_very_close_rain_01.wav` (the part after the thunder, from about 8.5 s to 12.3 s), with an equal-power crossfade at the loop point.
6. THE Processing_Script SHALL produce `prologue_thunder.ogg` as 6.0 s of the thunder file with a 1.0 s fade-out, positioned so that the main crack of the thunder lies 1.0 s after the start of the output file.
7. THE Processing_Script SHALL produce `prologue_horn.ogg` from the first blast of `352374_kinoton_cruise_ship_horn_3x_hq.mp3` only, 4.5 s long, with a 0.5 s fade-out.
8. THE Processing_Script SHALL produce `prologue_underwater.ogg` as a seamless loop of 10.0 s from `drone53.wav`, with an equal-power crossfade at the loop point and an offline low-pass filter.
9. THE Processing_Script SHALL measure the Day1_Reference_Level from the existing `.ogg` files at run time and SHALL normalise each Loop_Cue to the RMS of `ambience_deep_water.ogg` and each One_Shot_Cue to the peak of `hull_groan_01.ogg`.
10. WHEN the Processing_Script runs with `--check`, THE Processing_Script SHALL exit with a non-zero code IF any Prologue_File is not mono, IF a duration is outside its tolerance, IF a Loop_Cue RMS differs from the Day1_Reference_Level by more than 1.5 dB, IF a One_Shot_Cue peak differs from the reference peak by more than 1.0 dB, or IF a loop seam jumps by more than 0.02 of full scale.
11. WHEN the Processing_Script finishes, THE Processing_Script SHALL print one report line per Prologue_File with the duration, RMS (dBFS), peak (dBFS), file size in bytes and the Day1_Reference_Level used.
12. THE Processing_Script SHALL accept a `--selftest` argument that checks its pure helpers on synthetic signals and exits with code 0 when all pass.
13. THE project SHALL pin the Python packages of the Processing_Script in `tools/audio/requirements.txt` (numpy 2.1.1, scipy 1.14.1, soundfile 0.13.1).
14. THE `.gitignore` SHALL list `audio_src/`.

### Requirement 2: Import settings and no runtime bus change

**User Story:** As a developer, I want the loops set at import and the buses left alone, so that the web build plays the files without bus effects.

#### Acceptance Criteria

1. THE `.import` file of `prologue_waves.ogg`, `prologue_rain.ogg` and `prologue_underwater.ogg` SHALL set `loop=true`.
2. THE `.import` file of `prologue_thunder.ogg` and `prologue_horn.ogg` SHALL set `loop=false`.
3. THE PrologueAudio SHALL assign each player to the existing bus `Ambience` (waves, rain, drone) or `SFX` (horn, thunder, groan).
4. THE PrologueAudio SHALL NOT add a bus, remove a bus, rename a bus or add a bus effect at run time, and SHALL NOT change the volume of a bus.
5. THE PrologueAudio SHALL set the volume of its own `AudioStreamPlayer` nodes only.
6. THE project SHALL define no autoload other than `GameState` and `AudioManager`.

### Requirement 3: The pure timeline function

**User Story:** As a developer, I want every prologue sound level to be a pure function of the Prologue_Clock, so that the timeline is tested without audio.

#### Acceptance Criteria

1. THE PrologueSound SHALL provide `levels(t)` returning one Level in [0.0, 1.0] for each of the six Cues, for any finite `t`, treating `t` below 0.0 as 0.0 and `t` above `PrologueInfo.TOTAL_S` as `PrologueInfo.TOTAL_S`.
2. THE PrologueSound SHALL return the same result for the same `t` and SHALL read no scene, no autoload, no clock and no random state.
3. THE PrologueSound SHALL return 0.0 for `waves` and `rain` at `t` equal to 0.0, and SHALL raise each of them to its maximum Level by `t` equal to 0.5 s without ever decreasing in between.
4. THE PrologueSound SHALL hold `waves` and `rain` at their maximum Level from 0.5 s until `SinkingMath.UNDERWATER_S`.
5. THE PrologueSound SHALL lower `waves`, `rain` and `thunder` to 0.0 by `SinkingMath.UNDERWATER_S` plus 0.3 s and SHALL keep them at 0.0 afterwards.
6. THE PrologueSound SHALL return 0.0 for `drone` before `SinkingMath.UNDERWATER_S`, SHALL raise it to its shot Level by `SinkingMath.UNDERWATER_S` plus 1.0 s, and SHALL lower it to a text Level below the shot Level between 11.0 s and `PrologueInfo.SINKING_S`.
7. WHILE `t` is between `PrologueInfo.SINKING_S` and the start of the drone fade-out, THE PrologueSound SHALL return a `drone` Level above 0.0 and below the shot Level.
8. THE PrologueSound SHALL return 0.0 for `drone` at and after `PrologueInfo.SINKING_S + PrologueInfo.DAY_START_S` (28.0 s).
9. THE PrologueSound SHALL define the start time of each One_Shot_Cue as `horn` 0.3 s, `thunder` 4.0 s (the Lightning start `SinkingMath.LIGHTNING_S` minus the crack offset of 1.0 s) and `groan` `SinkingMath.GROAN_S`.
10. WHEN the Prologue_Clock moves from a previous time `p` to a time `t`, THE PrologueSound SHALL report a One_Shot_Cue as due exactly when `p` is below its start time and the start time is at most `t`.
11. THE PrologueSound SHALL return no `waves`, `rain` or `drone` Level that changes by more than `dt` times 4.0 between two times `dt` seconds apart, for `dt` of 0.05 s or less, so that no loop level makes a click. (A One_Shot_Cue Level steps from 0.0 at its start time, where its player starts, and is excluded.)
12. THE PrologueSound SHALL define every cue time and Level constant in one place, and no other script SHALL repeat those numbers.

### Requirement 4: The PrologueAudio node

**User Story:** As a player, I want the prologue sounds to follow the timeline and obey the browser's audio rules, so that the story opens with sound on the first click.

#### Acceptance Criteria

1. WHEN the Title_Click calls `Prologue.begin()`, THE PrologueAudio SHALL create its players, start the three Loop_Cues at Level 0.0 and begin applying `PrologueSound.levels(t)`, in the same call and without an `await`.
2. WHEN `Prologue.advance(delta)` runs in the SINKING or TEXT stage, THE PrologueAudio SHALL apply `PrologueSound.levels(Prologue_Clock)` to the player volumes.
3. WHEN a One_Shot_Cue is reported due, THE PrologueAudio SHALL play it exactly once, and SHALL NOT play it again until the next `begin()`.
4. WHEN the Level of a Cue is 0.0 and its sound can no longer rise (after its end time), THE PrologueAudio SHALL stop that player.
5. THE PrologueAudio SHALL NOT use a `Tween`, a `Timer` or a `SceneTreeTimer`; THE PrologueAudio SHALL advance only through `update(t)` calls made from the Prologue.
6. WHILE the Prologue is in the TITLE stage, THE PrologueAudio SHALL play no sound.
7. IF a Prologue_File is missing, THEN THE PrologueAudio SHALL play nothing for that Cue, raise no error and warn at most once for that Cue.
8. THE PrologueAudio SHALL load each file only after `ResourceLoader.exists(path)` returns true, and SHALL load files only from `res://` paths.
9. THE PrologueAudio SHALL expose `play_count(cue)`, `is_playing(cue)` and `playing_count()` so tests can read its state.
10. THE PrologueAudio SHALL keep every function under 40 lines, with static typing and private members prefixed by an underscore.

### Requirement 5: Stopping the prologue sounds

**User Story:** As a player, I want a skip to silence the prologue at once, so that no storm plays over the corridor.

#### Acceptance Criteria

1. WHEN the Prologue finishes by a skip (Esc or a click), THE PrologueAudio SHALL stop every prologue player in the same call, before the Prologue emits `finished`.
2. WHEN the Prologue finishes at the end of the text stage, THE PrologueAudio SHALL stop every prologue player before the Prologue emits `finished`.
3. WHEN `stop_all()` has run, THE PrologueAudio SHALL report `playing_count()` of 0 and SHALL ignore `update(t)` calls until the next `begin()`.
4. WHEN `Prologue.open()` is called again, THE PrologueAudio SHALL reset its one-shot record and stop every player.
5. WHEN `stop_all()` is called twice in a row, THE PrologueAudio SHALL end in the same state as after one call.

### Requirement 6: Day 1 audio starts only at the corridor reveal

**User Story:** As a player, I want the corridor sounds to start when the corridor appears, so that the prologue and the corridor do not overlap.

#### Acceptance Criteria

1. WHILE the Prologue is open and the corridor is hidden, THE Day1Scene SHALL NOT call `AudioManager.start()`, so that `AudioManager.is_running()` is false during the title, the shot and the text.
2. WHEN the Title_Click is handled, THE Day1Scene SHALL NOT call `AudioManager.start()` and SHALL NOT call `_ensure_audio_started()`.
3. WHEN the Corridor_Reveal runs on the natural end (Prologue_Clock 28.0 s), THE Day1Scene SHALL call `_ensure_audio_started()` exactly once, which resets and starts `AudioManager`.
4. WHEN the Prologue is skipped at any stage (Esc at the title, a click or Esc in the shot or the text), THE Day1Scene SHALL show the corridor and the card as it does now and SHALL start the Day1_Audio in the same Corridor_Reveal, after the PrologueAudio has stopped.
5. WHEN a catch restart or any scene reload starts a session in which the prologue was already seen, THE Day1Scene SHALL start the Day1_Audio in `_bind_audio()` as it does now, and the Prologue SHALL play no prologue sound.
6. WHEN `show_prologue` is false, THE Day1Scene SHALL start the Day1_Audio in `_bind_audio()` as it does now.
7. THE Day1Scene SHALL NOT connect `Prologue.began` to `_ensure_audio_started`.
8. THE Day1_Audio SHALL sound unchanged: THE spec SHALL NOT edit `audio_manager.gd`, `audio_logic.gd` or any Day 1 `.ogg` file.

### Requirement 7: The hull groan moves to the PrologueAudio

**User Story:** As a developer, I want the shot's hull groan to play while `AudioManager` is idle, so that the groan survives the new start order.

#### Acceptance Criteria

1. WHEN the Prologue_Clock crosses `SinkingMath.GROAN_S`, THE PrologueAudio SHALL play the `hull_groan` stream (from `AudioManager.resolve_stream(&"hull_groan")`) exactly once, on the `SFX` bus, at the volume `AudioManager.GROAN_VOLUME_DB`.
2. THE Prologue SHALL NOT call `AudioManager.play_hull_groan()`, because that function returns false while `AudioManager` is idle.
3. THE spec SHALL keep `AudioManager.play_hull_groan()` and its existing tests unchanged.

### Requirement 8: Rain in the sinking shot

**User Story:** As a player, I want rain falling in the first seconds of the shot, so that the night storm is visible as well as audible.

#### Acceptance Criteria

1. THE Rain_Layer SHALL draw rain as screen-space streaks from one shader `ColorRect` inside the shot's `SubViewport`, so that the streaks render at the PS1Viewport internal resolution and pass through the PS1 post pass.
2. THE SinkingShot SHALL add no 3D triangle for the rain, so that `SinkingShot.triangle_total()` stays at or below `SinkingMath.MAX_TRIANGLES` (800).
3. THE Rain_Layer SHALL draw each streak in one flat colour with one alpha value and a fixed slant, with no gradient, so that the post pass reduces the rain to few dithered colours.
4. THE SinkingMath SHALL provide `rain_strength(t)` returning 0.0 at `t` equal to 0.0, rising to 1.0 by 0.5 s, holding 1.0 until `SinkingMath.UNDERWATER_S` and returning 0.0 from `SinkingMath.UNDERWATER_S` on.
5. WHEN `SinkingShot.set_time(t)` runs, THE SinkingShot SHALL set the Rain_Layer strength to `SinkingMath.rain_strength(t)` and SHALL hide the Rain_Layer while the strength is 0.0.
6. THE Rain_Layer shader SHALL use the shader parameter `elapsed` set from `set_time(t)` and SHALL NOT use the built-in `TIME`, so that the rain follows the Prologue_Clock.
7. THE Rain_Layer SHALL be freed with the SinkingShot at the end of the SINKING stage and at a skip.

### Requirement 9: One lightning flash, safe for photosensitive players

**User Story:** As a player who is sensitive to flashing light, I want one short flash with no strobing, so that the storm is safe to watch.

#### Acceptance Criteria

1. THE SinkingMath SHALL provide `lightning(t)` returning a value from 0.0 to 1.0 for any finite `t`.
2. THE Lightning_Envelope SHALL be 0.0 before `SinkingMath.LIGHTNING_S` (5.0 s, equal to `FAST_ROLL_START_S`) and from 5.4 s on.
3. THE Lightning_Envelope SHALL have exactly one main peak of 1.0, held for 0.1 s from `SinkingMath.LIGHTNING_S`, followed by a decay to 0.0 over 0.1 s.
4. THE Lightning_Envelope SHALL have exactly one second flicker, smaller than half of the main peak, lasting 0.1 s after a 0.1 s pause.
5. THE Lightning_Envelope SHALL have a total duration (first non-zero sample to last non-zero sample) of 0.5 s or less.
6. THE Lightning_Envelope SHALL have at most two Flashes in total and at most two Flashes in any window of 1.0 s.
7. WHEN `SinkingShot.set_time(t)` runs, THE SinkingShot SHALL set the sky colour (the `Environment` background colour) between its base colour and a flash colour by `SinkingMath.lightning(t)`.
8. WHEN `Prologue._apply_fog()` runs, THE Prologue SHALL set the shot's fog colour between `FOG_COLOR` and a flash fog colour by `SinkingMath.lightning(t)`, on the Prologue's duplicate of the settings only.
9. THE flash SHALL change the sky colour and the fog colour only. THE Deck_Flicker SHALL change the window materials only. THE Lightning_Envelope SHALL NOT read the Deck_Flicker, and THE Deck_Flicker SHALL NOT read the Lightning_Envelope.
10. THE SinkingShot SHALL use its own copy of the `Environment` resource, so that a skip during the flash leaves no bright sky in the next shot.
11. THE Prologue SHALL restore the game's fog values after the shot, as it does now (`_restore_fog()`).

### Requirement 10: Credits

**User Story:** As the author, I want every new sound credited exactly, so that the CC-BY attribution is met and the disclosure is complete.

#### Acceptance Criteria

1. THE `game/lost_souls/audio/CREDITS.md` SHALL contain one row per Source_File: one row for `prologue_waves.ogg`, one row naming both `prologue_rain.ogg` and `prologue_thunder.ogg`, one row for `prologue_underwater.ogg`, and one row for `prologue_horn.ogg`.
2. THE row for the thunder source SHALL contain exactly the text: "Thunder, Very Close, Rain, 01" by InspectorJ (www.jshaven.com), CC-BY 3.0, https://creativecommons.org/licenses/by/3.0/, edited (trimmed, looped, mono)
3. THE `CREDITS.md` introduction SHALL state that every source is CC0 except the thunder source, which is CC-BY 3.0 and needs attribution.
4. THE row for each CC0 source SHALL name the author, the source URL, the licence CC0 and the modifications.
5. THE root `README.md` credits section SHALL name RandomMind, InspectorJ with the exact text of criterion 2, bretbernhoft and Kinoton.
6. THE spec SHALL add no in-game credits list, because the project has none; the attribution lives in `CREDITS.md` and `README.md`.
7. THE existing test `test_credits_coverage.gd` SHALL cover the five new `.ogg` files.

### Requirement 11: Tests and the existing tests that change

**User Story:** As a developer, I want every new behaviour tested and every changed behaviour's old test updated, so that the suite stays honest.

#### Acceptance Criteria

1. THE spec SHALL add the test suites listed in the design (Groups A to F), and every test SHALL be a required task with no optional marker.
2. THE property tests SHALL use the gdUnit4 fuzzers with the fixed seed 42 and at least 500 iterations.
3. THE tests SHALL assert relations (order, bounds, counts), not recomputed formulas.
4. WHEN the Day 1 audio start moves, THE spec SHALL update the tests that assume the audio starts on the Title_Click, and SHALL NOT loosen any other assertion.
5. THE test `test_prologue_forbidden_names.gd` SHALL still pass with the new files, and the `game/lost_souls` scan SHALL find none of the twelve forbidden names.
6. THE test `test_sinking_shot.gd` SHALL still pass with the shot at 800 or fewer triangles.
7. THE loudness of the Prologue_Files SHALL be checked by the Processing_Script report and recorded in `docs/progress.md`, not by gdUnit4.
8. THE whole suite SHALL pass with 0 failures and 0 orphans.

### Requirement 12: Web export, size and publication

**User Story:** As a judge, I want the live web build to play the prologue with sound, so that I hear the story in one click.

#### Acceptance Criteria

1. WHEN the code and tests are complete, THE Agent SHALL run `tools/export_web.ps1` and the export SHALL exit with code 0 with no forbidden fragment in the pack scan.
2. WHEN the export succeeds, THE Agent SHALL report the sizes of `index.pck`, `build/web/` and the zip, and the growth against the previous publication (pck 603,956 bytes, total 40,453,333 bytes, zip 10,628,921 bytes), and the sizes SHALL stay within the Web_Budget.
3. WHEN the export succeeds, THE Agent SHALL confirm that each Prologue_File is in `index.pck`.
4. WHEN the sandbox allows it, THE Orchestrator SHALL run `tools/publish_web.ps1` from a clean tree, and THE Agent SHALL NOT edit `gh-pages` by hand.
5. THE Agent SHALL push only `feature/prologue-sound`, with the explicit refspec `refs/heads/feature/prologue-sound:refs/heads/feature/prologue-sound`, with no `--force`, no `--force-with-lease`, no `+` refspec, and no push to `main`.
6. THE Agent SHALL open no pull request.
7. IF the sandbox blocks the publish or a push, THEN THE Agent SHALL report that and leave it to the Orchestrator.

### Requirement 13: Documentation and disclosure

**User Story:** As the author of the write-up, I want the docs to say exactly what was checked and what was not.

#### Acceptance Criteria

1. THE `docs/progress.md` SHALL get one entry for this spec with the decisions, the new and changed tests, the whole-suite total, the loudness report, the file sizes, the pack scan and the push result.
2. THE `docs/web-build.md` SHALL get a republish row and the browser checklist row G: prologue sound, rain and lightning in Chrome, state NOT VERIFIED; Firefox deferred by the user.
3. THE `docs/kiro-usage.md` SHALL get one bullet for this spec, and SHALL record any code written by Claude.
4. THE docs SHALL record these risks as NOT VERIFIED: sample playback looping on the web, the audio unlock now that `AudioManager.start()` runs later, file size, photosensitivity, and the rain shader cost.
5. THE docs SHALL state no browser result that the Agent did not observe.

### Requirement 14: Scope and independence

**User Story:** As the project owner, I want this change to stay small, so that "small and finished beats big and broken".

#### Acceptance Criteria

1. THE spec SHALL NOT edit `game/addons/`, `player.gd`, `flashlight.gd`, `audio_manager.gd`, `audio_logic.gd` or `default_bus_layout.tres`.
2. THE spec SHALL edit only these existing game files: `prologue.gd`, `day1_scene.gd`, `sinking_math.gd`, `sinking_shot.gd`, `CREDITS.md`, the `.import` files of the new sounds, and the tests listed in the design.
3. THE spec SHALL add no autoload, no input action, no network call and no file read from `user://`.
4. THE spec SHALL build no new level geometry and no new enemy behaviour.
5. THE spec SHALL NOT change the Deck_Flicker, the camera, the fog keys or the timeline of `PrologueInfo`.

### Requirement 15: Change request: a 20 second opening shot (task 14)

**User Story:** As a player, I want the opening to start on the deck, cut to the outside, show lightning strike the ship and then show her sink slowly and upright, so that the story opens with a cause and a slow loss.

This requirement and Requirements 16 to 21 supersede every time, sound level and shot rule of Requirements 3, 8, 9 and 14.5 where they differ (the 5.0 s flash, the 12 s shot, the groan at 5.0 s, the 4.0 s thunder start, the 8.5 s dive). The earlier text stays as history.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define `SINKING_S` as 20.0 and `CUT_S` as 6.0, and SHALL keep `TEXT_S` at 17.0, so that `TOTAL_S` is 37.0.
2. THE SinkingMath SHALL define `DECK_END_S` and `CUT_S` as 6.0, `STRIKE_S` as 7.5, `SINK_START_S` as 8.0, `SINK_END_S` as 16.0, `UNDERWATER_S` as 16.5 and `SETTLE_S` as 19.0.
3. THE PrologueInfo SHALL define `shot_at(elapsed)` so that it returns DECK for an elapsed time below `CUT_S` (a negative time counts as 0.0) and EXTERIOR from `CUT_S` on.
4. WHEN the Shot_Clock reaches `CUT_S`, THE Prologue SHALL free the Deck_Shot, show the Exterior_Shot and emit the signal `cut` exactly once.
5. WHEN the Shot_Clock reaches `SINKING_S`, THE Prologue SHALL enter the TEXT stage, with the same five lines and the same timing as before, shifted by 8.0 s.
6. THE SinkingMath SHALL define no function named `roll`, `rock` or `list_ease` and no constant whose name starts with `ROLL_` or `LIST_`, and SHALL define none of `FAST_ROLL_START_S`, `SURFACE_BREAK_S`, `SUBMERGED_S` and `GROAN_S`.
7. THE SinkingMath, THE DeckMath and THE PrologueSound SHALL return every value as a pure function of the clock and the constants, with no random number and no engine time.
8. WHEN the Prologue is skipped, THE Prologue SHALL free whichever shots exist and stop every prologue sound in the same call, as before.

### Requirement 16: The deck shot (task 14)

**User Story:** As a player, I want to stand on the open promenade deck for six seconds while the sea gets rougher, so that I feel the storm before I see the ship.

#### Acceptance Criteria

1. WHILE the Shot_Clock is below `CUT_S`, THE Prologue SHALL show the Deck_Shot from a first-person camera 1.6 m above the deck, looking along the deck toward the rail and the sea, with no player control and no HUD.
2. THE Deck_Shot SHALL be one separate scene, `res://lost_souls/level/deck_shot.tscn`, with the script `deck_shot.gd` (`class_name DeckShot`), mounted beside the Exterior_Shot in the same SubViewport of the PS1Viewport.
3. THE DeckShot SHALL draw a deck plane, a rail, a wall with lit windows, four deck props (bollard, bench, life ring, crate), four Water_Sheets, eight Spray quads and a sea plane with a horizon quad.
4. THE DeckMath SHALL return a wave amplitude from `wave_amplitude(t)` that rises from 0.4 m at 0.0 s to 2.0 m at `DECK_END_S` and never decreases.
5. THE DeckShot SHALL write that amplitude to the `wave_amp` uniform of the Sea_Material every frame, so that the swells get taller over the 6 s.
6. THE DeckMath SHALL return a Sheet_Coverage from `sheet_coverage(t)` that is above 0.0 and below 0.5 for t from 0.0 to `DECK_END_S` and never decreases.
7. THE DeckMath SHALL return a sheet depth and a sheet tint that never decrease from 0.0 s to `DECK_END_S`, so that the Water_Sheets spread and deepen.
8. THE DeckMath SHALL return a camera sway amplitude from `sway_amplitude(t)` that never decreases, starts at 0.6 degrees, ends at 2.5 degrees and is an affine function of `wave_amplitude(t)`.
9. THE DeckMath SHALL return a Spray envelope from `spray_envelope(t)` that never decreases and a Spray scale for each of the eight quads that is never above that envelope.
10. WHILE the Shot_Clock is from `RAIN_FADE_IN_S` to `CUT_S`, THE DeckShot SHALL show a RainLayer with a strength of 1.0.
11. THE DeckShot SHALL use the project's `ps1_surface` shader for every mesh except the sea, which SHALL use the inline Sea_Material, and SHALL add no shader file.
12. THE DeckShot SHALL contain at most 800 triangles, counted by `SinkingShot.count_triangles`, and the design table SHALL give the count per group.
13. WHILE the Shot_Clock is below `CUT_S`, THE Prologue SHALL drive the fog near and far from `DeckMath.fog_near(t)` and `DeckMath.fog_far(t)` every frame.

### Requirement 17: The exterior shot: strike and upright sinking (task 14)

**User Story:** As a player, I want lightning to hit the funnel and the ship to go straight down, slowly, so that the loss feels heavy and not like a toy turning over.

#### Acceptance Criteria

1. THE SinkingMath SHALL define `LIGHTNING_S` as `STRIKE_S`, and `lightning(t)` SHALL keep the envelope of the first build: one main flash and one smaller flicker, with at most two rising edges and a total length of 0.4 s.
2. WHEN `lightning(t)` is at or above `BOLT_VISIBLE_MIN` (0.5), THE SinkingShot SHALL show the Bolt, and WHILE `lightning(t)` is below that value, THE SinkingShot SHALL hide the Bolt.
3. THE SinkingMath SHALL return three Bolt points from `bolt_points()` whose last point is the funnel top of the ship at `STRIKE_S` and whose first point is at least 20 m above it.
4. THE SinkingMath SHALL start the Deck_Flicker at `STRIKE_S` and put out every deck light by `STRIKE_S` plus 0.5 s, and `lightning(t)` and `deck_light(deck, t)` SHALL share no value other than `STRIKE_S`.
5. THE SinkingMath SHALL return a ship transform whose rotation about the ship's long axis is 0.0 at every t from 0.0 to `SINKING_S`.
6. THE SinkingMath SHALL return a bow-down pitch from `pitch(t)` that is 0.0 up to `SINK_START_S`, never decreases, and never exceeds `PITCH_MAX_RAD` (4 degrees).
7. THE SinkingMath SHALL return a ship height from `ship_y(t)` that never rises from `SINK_START_S` to `SINKING_S` and equals `SHIP_REST_Y` from `SETTLE_S` on.
8. THE SinkingMath SHALL return a `hull_top_y(t)` that is above `SURFACE_Y` at `SINK_END_S` minus 1.0 s and below `SURFACE_Y` at `SINK_END_S`, so that the last of the ship goes under between 15.0 s and 16.0 s.
9. WHILE `t` is from `SINK_START_S` to `SINK_END_S`, THE SinkingMath SHALL lower the ship at no more than 3.0 m/s, so that the waterline creeps up the hull over about 8 s.
10. THE SinkingMath SHALL return a camera whose speed never exceeds `CAMERA_MAX_SPEED`, whose position stays on the bow side (+X) and beam side (+Z) of the ship, and whose target is the point `FOLLOW_OFFSET_Y` above the ship's origin from `SINK_START_S` on.
11. THE SinkingMath SHALL return a camera height of 0.0 at `UNDERWATER_S`, and THE SinkingShot SHALL hide the cliffs, the village and the stars from `UNDERWATER_S`.
12. THE SinkingMath SHALL return a fog far distance that never decreases from `FOG_REVEAL_START_S` (`SINKING_S` minus 3.0) to `SINKING_S`.
13. THE SinkingMath SHALL emit bubble 0 at `UNDERWATER_S` and bubble 23 before `SINKING_S`.
14. THE SinkingMath SHALL return a rain strength of 0.0 from `UNDERWATER_S` on and above 0.0 at every t from 0.0 (after its fade-in) to `UNDERWATER_S`.

### Requirement 18: Triangle budgets (task 14)

**User Story:** As a developer, I want each shot to stay inside the 800 triangle budget, so that the web build keeps its frame rate.

#### Acceptance Criteria

1. THE SinkingShot SHALL contain at most 800 triangles, and its per-group table in the design SHALL total 792 with the Bolt group of 4 triangles and the cliffs cut to 7 boxes.
2. THE DeckShot SHALL contain at most 800 triangles, and its per-group table in the design SHALL total 362.
3. WHEN a mesh is added to either shot, THE triangle counter test SHALL fail if the total exceeds 800.
4. THE Bolt SHALL be two `QuadMesh` strips drawn in the 3D scene, and THE RainLayer SHALL stay a 2D overlay that adds no triangle.

### Requirement 19: Sound changes (task 14)

**User Story:** As a player, I want rough waves on the deck, one loud crack at the strike and a hull groan as she starts to sink, so that the sound follows the picture.

#### Acceptance Criteria

1. THE PrologueSound SHALL define `THUNDER_START_S` as `STRIKE_S` minus `THUNDER_CRACK_IN_FILE_S`, which is 6.5 s, and `GROAN_START_S` as `SINK_START_S`, which is 8.0 s.
2. THE PrologueSound SHALL return a waves level that rises from `WAVES_DECK_START` (0.8) to `WAVES_DECK_END` (0.95) over the 6 s of the Deck_Shot and never decreases in that span.
3. WHEN the Shot_Clock passes `CUT_S`, THE PrologueSound SHALL lower the waves level to `WAVES_EXTERIOR` and the rain level from `RAIN_MAX` to `RAIN_EXTERIOR` over `CUT_BED_FADE_S` (0.5 s).
4. THE PrologueSound SHALL define `THUNDER_GAIN_DB` as 3.0, and THE PrologueAudio SHALL add that gain to the thunder player's volume in `_base_db`, in the same way as the groan's `GROAN_VOLUME_DB`.
5. THE PrologueSound SHALL return a Duck gain from `duck_gain(t)` that is 1.0 up to 7.4 s, falls to 0.7079 (minus 3.0 dB) by 7.5 s, holds until 8.5 s, rises back to 1.0 by 9.0 s, and is 1.0 afterwards.
6. THE PrologueSound SHALL multiply the waves level and the rain level, and no other level, by the Duck gain.
7. THE PrologueSound SHALL expose the player gain of every cue as `base_db(cue)` (the groan and the thunder only; PrologueAudio uses it), and the levels from `levels(t)`; the measured mix of Requirement 22.4 reads both through a fixture.
8. THE Mix_Peak SHALL be at most minus 1.0 dBFS over 0 to `TOTAL_S`, crack included.
9. THE PrologueSound SHALL return an RMS estimate from `rms_estimate_dbfs(t)` as the power sum of the recorded file RMS values with the same levels and gains, and the estimate SHALL be at most minus 10.0 dBFS at every t.
10. WHEN the Shot_Clock reaches `UNDERWATER_S`, THE PrologueSound SHALL fade the waves, the rain and the thunder out over 0.3 s and fade the drone in over 1.0 s.
11. THE PrologueSound SHALL ease the drone down to its under-text level over the last second of the shot (`SINKING_S` minus 1.0 to `SINKING_S`) and fade it out from `SINKING_S` plus 13.0 to `SINKING_S` plus `DAY_START_S` (36.0 s).
12. THE spec SHALL change no audio file, no bus, no bus effect and no limiter, and every level change SHALL be a pure gain in `PrologueSound`.
13. WHEN the Prologue is skipped, THE PrologueAudio SHALL stop every sound at once, and THE Day1_Audio SHALL start only at the Corridor_Reveal, as before.

### Requirement 20: The new text line (task 14)

**User Story:** As a player, I want the second line to say the ship sank, so that the text matches the picture of an upright sinking.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define `TEXT_LINES` line 2 as exactly "The night she sank, all crew were trapped within." and SHALL keep lines 1, 3, 4 and 5 unchanged.
2. THE test `test_prologue_info.gd` SHALL assert the five strings, character for character, with the new line 2.
3. THE docs and specs that quote the old line SHALL carry a note that task 14 superseded it, and none SHALL be rewritten.

### Requirement 21: Tests, docs and publication for the change request (task 14)

**User Story:** As the author, I want every replaced behaviour tested again, the new shot looked at in rendered frames and the web build republished, so that the live build matches the spec.

#### Acceptance Criteria

1. THE test suites that asserted the roll, the capsize, the 12 s shot or the 5.0 s timing SHALL be replaced by tests of the new behaviour, and no replaced assertion SHALL be weakened.
2. THE test suite SHALL cover: the deck shot from 0.0 s to 6.0 s and the exterior from 6.0 s; one cut; one lightning flash at 7.5 s; a roll of 0 at every t; a ship height that never rises from 8.0 s to 16.0 s; underwater at 16.5 s; rain until 16.5 s and none after; the text stage at 20.0 s; both shots at or below 800 triangles; the new line 2; the cue times, the thunder gain and the duck window; the waves level rising over 0.0 s to 6.0 s; a growing sway; a growing Sheet_Coverage; and the PS1 shader checks.
3. THE Agent SHALL render a contact sheet of the 17 frames named in the design in a windowed `opengl3` run, with the fog driven every frame from `SinkingMath` or `DeckMath`, and SHALL report the path of the sheet and say nothing about how the frames look.
4. THE Agent SHALL re-export the web build, scan the pack and check the size budgets, and SHALL record the sizes and the growth.
5. THE Orchestrator SHALL run `tools/publish_web.ps1` from a clean tree and fast-forward `gh-pages`, and THE Agent SHALL push `feature/prologue-sound` with an explicit refspec, never push `main` and open no pull request.
6. THE docs SHALL state that the Chrome check of the new shots and sounds is NOT VERIFIED and that Firefox is deferred by the user, and SHALL mark neither as checked.

### Requirement 22: Clearly louder thunder (task 15)

**User Story:** As a player, I want the thunder crack to be clearly louder than in commit `1a2d75e`, so that the strike lands hard without the mix clipping.

This requirement supersedes Requirements 19.4 (gain 3.0 dB), 19.5 (duck depth) and 19.8 (the range of the peak bound) where they differ. The design derives the file ceiling from the combined bound.

#### Acceptance Criteria

1. THE PrologueSound SHALL define `THUNDER_MAX` as 1.0 and `THUNDER_GAIN_DB` as 3.8 (headroom fix; it was 6.0), and THE PrologueAudio SHALL add `THUNDER_GAIN_DB` to the volume of the thunder player through `PrologueSound.base_db`. THE PrologueSound SHALL define `GROAN_PROLOGUE_DB` (minus 6.0) and add it to `AudioManager.GROAN_VOLUME_DB` for the groan player in `base_db`; `AudioManager.GROAN_VOLUME_DB` SHALL stay minus 10.0.
2. THE PrologueSound SHALL define `DUCK_DB` as minus 6.0 with the window of the first build unchanged (`DUCK_START_S` 7.4 s, 0.1 s down, `DUCK_END_S` 9.0 s, 0.5 s up), so that `duck_gain(t)` equals 0.5012 within 0.001 from `STRIKE_S` to `DUCK_END_S` minus `DUCK_UP_S`.
3. THE thunder Prologue_File SHALL have a decoded peak of minus 10.5 dBFS within 0.1 dB (the Thunder_Ceiling).
4. THE PrologueSound SHALL hold `MIX_PEAK_DBFS`, the Mix_Peak written by `tools/audio/mix_prologue.py` (decoded files laid on the prologue clock, loop phases swept, 4x oversampled peak included), and the test SHALL assert it is at most minus 1.0 dBFS (`MIX_LIMIT_DBFS`), and SHALL assert that the fixture of levels the measurement used equals `levels(t)` and `base_db(cue)` of the game, so the measurement cannot go stale. If the measured mix is above the limit, the Prologue_Files are changed offline (soft limit), not the requested levels.
5. THE PrologueSound SHALL return an RMS estimate of at most minus 10.0 dBFS at every t from 0.0 to `TOTAL_S`.
6. THE thunder cue, as played, SHALL have an RMS over 7.5 s to 10.0 s that is at least 5.0 dB above the value of commit `1a2d75e` (minus 23.13 dBFS), where the played RMS is the RMS of the file window 1.0 s to 3.5 s plus `THUNDER_GAIN_DB` plus the dB value of `THUNDER_MAX`.
7. THE docs SHALL record the thunder gain in dB and the thunder RMS gain over `1a2d75e`, both measured from the committed files, and SHALL record the Mix_Peak with its time.

### Requirement 23: Offline thunder and surf files (task 15)

**User Story:** As a developer, I want the louder thunder and one rougher wave layer produced by the committed script, so that both are reproducible and baked for the web build.

#### Acceptance Criteria

1. THE Processing_Script SHALL produce `prologue_thunder.ogg` from the same source section as before, with the crack 1.0 s into the file, a 5 ms fade-in, a soft limiter that raises the rumble after the crack relative to the crack, a 1.0 s fade-out and a peak at the Thunder_Ceiling, and SHALL apply no exponential decay after the crack.
2. THE Processing_Script SHALL produce `prologue_surf.ogg` as a mono, 44100 Hz, Ogg Vorbis loop of 10.0 s from the loudest steady 12 s window of `VistulaShort.mp3`, with a low-shelf boost, a 1.0 s equal-power crossfade at the loop point, the RMS of the Day1_Reference_Level and a peak limit at minus 1.0 dBFS.
3. WHEN the Processing_Script runs with `--check`, THE Processing_Script SHALL exit with a non-zero code IF the decoded thunder peak differs from the Thunder_Ceiling by more than 0.1 dB, IF the thunder RMS over the file window 1.0 s to 3.5 s is below minus 24.13 dBFS, or IF `prologue_surf.ogg` is not mono, is outside 10.0 s plus or minus 0.25 s, has an RMS more than 1.5 dB from the Day1_Reference_Level or has a loop seam above the limit of Requirement 1.10.
4. WHEN the Processing_Script finishes, THE Processing_Script SHALL print the thunder peak and RMS for the file windows 0.0 s to 0.95 s, 0.95 s to 2.25 s, 2.25 s to 6.0 s and 1.0 s to 3.5 s, and the surf peak and RMS.
5. THE `.import` file of `prologue_surf.ogg` SHALL set `loop=true`.
6. THE `CREDITS.md` SHALL contain one row for `prologue_surf.ogg` that names RandomMind, the source URL, the licence CC0 and the modifications, and the thunder row SHALL keep the attribution text of Requirement 10.2 unchanged.
7. THE two changed or new files SHALL together be at most 200,000 bytes, and THE web build SHALL stay within the Web_Budget.
8. THE spec SHALL change no Prologue_File other than `prologue_thunder.ogg` and SHALL add no file other than `prologue_surf.ogg`.

### Requirement 24: Rain sound until the rain disappears (task 15)

**User Story:** As a player, I want to hear the rain for as long as I see it, so that the sound and the picture end together.

This requirement supersedes the exterior rain level of Requirement 19.3 (`RAIN_EXTERIOR` 0.12).

#### Acceptance Criteria

1. THE SinkingMath SHALL define the constant `RAIN_FADE_OUT_S` as 0.3 and SHALL return a `rain_strength(t)` that equals 1.0 from `RAIN_FADE_IN_S` to `UNDERWATER_S` minus `RAIN_FADE_OUT_S`, falls linearly to 0.0 at `UNDERWATER_S`, and is 0.0 from `UNDERWATER_S` on.
2. THE PrologueSound SHALL return a `rain` Level equal to `RAIN_MAX` times `SinkingMath.rain_strength(t)` times `duck_gain(t)` for every t.
3. WHILE the Prologue_Clock is from `RAIN_FADE_IN_S` to `UNDERWATER_S` minus `RAIN_FADE_OUT_S`, THE PrologueSound SHALL return a `rain` Level equal to `RAIN_MAX` times `duck_gain(t)`, so that the Level is `RAIN_MAX` (0.25 after the headroom fix) outside the duck window and does not drop at the Cut.
4. THE PrologueSound SHALL return a `rain` Level of 0.0 from `UNDERWATER_S` on.
5. THE project SHALL define the rain fade length in one constant, `SinkingMath.RAIN_FADE_OUT_S`, and THE PrologueSound SHALL define no `RAIN_EXTERIOR` and no second rain fade constant.
6. THE PrologueSound SHALL keep the fade-out of the waves, the surf and the thunder at `UNDERWATER_S` over `OUTDOOR_FADE_OUT_S` (0.3 s) as in the first build.

### Requirement 25: Rougher sea in the picture (task 15)

**User Story:** As a player, I want the sea to get rougher and white water to wash over the decks as the ship goes down, so that the loss looks violent.

This requirement supersedes the fixed sea amplitude of 0.8 m in Requirement 17 and the foam window of the first build.

#### Acceptance Criteria

1. THE SinkingMath SHALL return a sea amplitude from `wave_amplitude(t)` that is 0.8 m up to `SINK_START_S`, 1.6 m from `SINK_END_S` on, and never decreases between.
2. THE SinkingMath SHALL return a crest sharpness from `crest_sharpness(t)` that is 0.0 up to `SINK_START_S`, 0.4 from `SINK_END_S` on, and never decreases between, and a whitecap threshold from `cap_threshold(t)` that is 1.0 up to `SINK_START_S`, 0.7 from `SINK_END_S` on, and never increases between.
3. THE SinkingMath SHALL return a `wave_height(x, z, t)` whose magnitude is at most `wave_amplitude(t)` for any `x`, `z` and `t`.
4. WHEN `SinkingShot.set_time(t)` runs, THE SinkingShot SHALL write the values of `wave_amplitude(t)`, `crest_sharpness(t)` and `cap_threshold(t)` to the uniforms `wave_amp`, `crest` and `cap_threshold` of the sea material, and SHALL write no value derived from `TIME`.
5. THE sea shader SHALL draw a white whitecap on every fragment of the front face where the wave value at the fragment position is at or above `cap_threshold` and a fine speck pattern (`SinkingMath.cap_speck`, at least `CAP_SPECK_MIN`) is on, so that the crests are sharp and white without any new triangle.
6. THE SinkingMath SHALL return a foam scale from `foam_scale(i, t)` that is 0.0 up to `FOAM_START_S` (`SINK_START_S`) and from `FOAM_END_S` (`UNDERWATER_S`) on, above 0.0 between, and never decreasing from `FOAM_START_S` to `SINK_END_S`.
7. THE SinkingMath SHALL return a foam position from `foam_position(i, t)` whose distance from the ship axis never increases from `SINK_START_S` to `SINK_END_S`, from 2.3 m to 0.3 m, and whose height is `FOAM_LIFT_M` above `sea_mesh_height(x, z, t)`, the height of the drawn sea mesh at that point.
8. THE SinkingShot SHALL reuse the five foam quads (10 triangles), SHALL add no triangle, and SHALL stay at or below `MAX_TRIANGLES` (800) with the group table total unchanged at 792.
9. THE SinkingMath SHALL keep `ship_transform(t)`, `camera_pose(t)`, `fog_near(t)` and `fog_far(t)` unchanged, and every new function SHALL be a pure function of `t` and the constants.

### Requirement 26: Rougher waves in the sound (task 15)

**User Story:** As a player, I want the waves to grow louder and rougher as the ship goes down, so that the sound follows the sea.

This requirement supersedes the constant `WAVES_EXTERIOR` hold of Requirement 19.3 from `SINK_START_S` on.

#### Acceptance Criteria

1. THE PrologueSound SHALL return a `waves` Level that equals `WAVES_EXTERIOR` times `duck_gain(t)` from `CUT_S` plus `CUT_BED_FADE_S` to `SINK_START_S`, rises to `WAVES_SINK_END` (0.25 after the headroom fix) at `SINK_END_S` along a smoother-step curve, and never decreases from `SINK_START_S` to `SINK_END_S`.
2. THE PrologueSound SHALL define a seventh Cue `surf` (a Loop_Cue) with a Level of 0.0 up to `SINK_START_S`, a Level that rises to `SURF_MAX` (0.25 after the headroom fix) at `SINK_END_S` along the same curve and never decreases between, and no Duck_Gain.
3. THE PrologueSound SHALL fade the `surf` Level to 0.0 at `UNDERWATER_S` plus `OUTDOOR_FADE_OUT_S` and SHALL keep it at 0.0 afterwards, as for the `waves` Level.
4. WHEN the Title_Click calls `Prologue.begin()`, THE PrologueAudio SHALL create a seventh player named `Surf` on the `Ambience` bus and start it at silence with the other Loop_Cues.
5. IF `prologue_surf.ogg` is missing, THEN THE PrologueAudio SHALL play nothing for the `surf` Cue, raise no error and warn at most once.
6. THE PrologueSound SHALL return no `waves`, `rain`, `surf` or `drone` Level that changes by more than `dt` times 4.0 between two times `dt` seconds apart, for `dt` of 0.05 s or less.

### Requirement 27: Fade to black before the words (task 15)

**User Story:** As a player, I want the underwater picture to fade to black before the first line of text, so that the shot does not cut hard into the text.

#### Acceptance Criteria

1. THE PrologueInfo SHALL define `FADE_START_S` as 18.0 and `FADE_END_S` as 19.5, and SHALL define `fade_alpha(elapsed)` that is 0.0 up to `FADE_START_S`, rises linearly to 1.0 at `FADE_END_S`, and is 1.0 from `FADE_END_S` to `TOTAL_S`.
2. THE PrologueInfo SHALL define `shot_visible_at(elapsed)` that is true below `FADE_END_S` and false from `FADE_END_S` on (a negative time counts as 0.0).
3. WHILE the stage is SINKING and `fade_alpha` is above 0.0, THE Prologue SHALL draw a black overlay above the shot viewport with the alpha `fade_alpha(Prologue_Clock)`, set from `advance(delta)` with no `Tween`, no `Timer` and no animation node.
4. WHEN the Prologue_Clock reaches `FADE_END_S` in the SINKING stage, THE Prologue SHALL hide the shot viewport and SHALL make no further `set_time` or fog call on the shot, so that no frame of the underwater view is drawn from `FADE_END_S` on.
5. WHILE the Prologue_Clock is from `FADE_END_S` to `SINKING_S`, THE Prologue SHALL show a fully black screen.
6. WHEN the Prologue_Clock reaches `SINKING_S`, THE Prologue SHALL enter the TEXT stage at the same time as before (20.0 s), with the black background of the text stage, so that the text follows the black screen without a cut.
7. THE PrologueSound SHALL keep the `drone` Level across the fade unchanged, so that the drone carries on from 18.0 s to 20.0 s.
8. WHEN the Prologue is skipped at any time, including during the fade, THE Prologue SHALL free the shots and the overlay, stop every prologue sound and finish in the same call, as before.

### Requirement 28: Tests, docs and publication for change request 2 (task 15)

**User Story:** As the author, I want every changed value tested, the new frames looked at and the web build republished, so that the live build matches the spec.

#### Acceptance Criteria

1. THE test suite SHALL replace every existing test that asserts a superseded value (`THUNDER_MAX` 0.75, `THUNDER_GAIN_DB` 3.0, `DUCK_DB` minus 3.0, `RAIN_EXTERIOR`, the sea amplitude 0.8, the peak bound range and the five-file list), one for one, as the design table lists, and no replaced assertion SHALL be weakened.
2. THE test suite SHALL cover: the thunder gain and `THUNDER_MAX` values, the duck depth, the thunder file peak constant at or below minus 1 dBFS and at the Thunder_Ceiling, the measured Mix_Peak at most minus 1.0 dBFS and the fixture equal to the game levels, the thunder RMS gain of at least 5 dB, the rain Level at the deck level until the fade and equal to the visual fade, a single rain fade constant, the waves, surf and sea amplitude rising monotonically from 8.0 s to 16.0 s, at most 800 exterior triangles, a black screen from 19.5 s to the text, and no frame of the underwater view from 19.5 s.
3. THE Agent SHALL render a contact sheet of 21 frames (the 17 frames of task 14 and 15.5, 18.75, 19.5 and 20.0 s) in a windowed `opengl3` run, SHALL report the path and the mean luminance of each frame, and SHALL say nothing about how the frames look.
4. THE Agent SHALL re-export the web build, scan the pack and record the sizes and the growth against the previous publication (pck 878,316 bytes, total 40,727,693 bytes, zip 10,882,699 bytes).
5. THE Orchestrator SHALL run `tools/publish_web.ps1` from a clean tree, and THE Agent SHALL push `feature/prologue-sound` with an explicit refspec and fast-forward `gh-pages` with an explicit refspec, never push `main`, use no force and open no pull request.
6. THE docs (`docs/web-build.md`, `docs/progress.md`, `docs/kiro-usage.md`) SHALL record the change, SHALL state that the Chrome check of the new sounds and pictures is NOT VERIFIED and that Firefox is NOT VERIFIED (deferred by the user), and SHALL contain no email address.
7. THE spec SHALL leave `product.md` and `game/addons/` unchanged.

### Requirement 29: Big swells and a wavy horizon in the exterior shot (task 16)

**User Story:** As a player, I want the sea around the sinking ship to rise into rolling hills of water with a wavy horizon, so that the storm looks strong enough to take her.

This requirement supersedes Requirements 25.1 to 25.3 (amplitude 1.6 m, crest 0.4) and the 6 by 6 cell sea plane. `cap_threshold(t)` and `sea_ramp(t)` are unchanged, so the whitecap rule and the surf sound keep their curves.

#### Acceptance Criteria

1. THE SinkingMath SHALL return a `wave_amplitude(t)` of 0.8 m up to `SINK_START_S`, of `SWELL_AMPLITUDE_END_M` (3.6 m) from `SWELL_END_S` (12.0 s) on, and never decreasing between.
2. THE SinkingMath SHALL return a `crest_sharpness(t)` of 0.0 up to `SINK_START_S`, of `CREST_END` (0.6) from `SWELL_END_S` on, and never decreasing between.
3. THE SinkingMath SHALL return a `wave_norm(x, z, t)` in [-1.0, 1.0] and a `wave_height(x, z, t)` whose magnitude is at most `wave_amplitude(t)`, for any `x`, `z` and `t`.
4. THE SinkingMath SHALL give the Horizon_Waviness at the times 8.0 s to 16.0 s in steps of 0.5 s as a non-decreasing sequence, with the value at 16.0 s at least 2.5 times the value at 8.0 s and the value at 12.0 s at least 2.0 m.
5. THE SinkingShot SHALL draw the exterior sea as the Sea_Grid, one `PlaneMesh` of 14 by 6 cells (168 triangles) with a `custom_aabb` that holds the whole moved grid, and THE Exterior_Sea_Shader SHALL place each vertex on its node of `SEA_A_NODES` and `SEA_C_NODES` along the View_Axis.
6. THE SinkingMath SHALL return a `sea_mesh_height(x, z, t)` equal to the node height at every grid node and equal to the linear interpolation of the three node heights of the triangle holding `(x, z)`, with the triangle split of the `PlaneMesh` index order.
7. THE Exterior_Sea_Shader SHALL tint every vertex between a trough colour and a crest colour by `SinkingMath.sea_tint(h, t)`, where the crest colour is at least 0.15 brighter in luminance than the trough colour and `sea_tint` never decreases as `h` rises.
8. THE Exterior_Sea_Shader SHALL keep the whitecap rule of Requirement 25.5 (`cap_threshold`, the speck pattern of at least `CAP_SPECK_MIN`), the back-face branch, the moon band, the PS1 vertex snap and the fog lines, and SHALL use no `TIME`.
9. WHEN `SinkingShot.set_time(t)` runs, THE SinkingShot SHALL write `elapsed`, `wave_amp`, `crest`, `cap_threshold`, the Final_Surge factor and the three Breaker centres and heights to the sea material, each from its `SinkingMath` function.
10. THE SinkingShot SHALL remove the flat horizon quad `Water/Horizon` from the Exterior_Shot, so that the edge of the Sea_Grid is the horizon.
11. FOR ALL Sample_Clock times from `CUT_S` to `SINK_END_S`, THE SinkingMath SHALL keep the exterior camera at least 1.0 m above `sea_mesh_height` at the camera position.
12. THE SinkingMath SHALL keep `ship_transform(t)`, `camera_pose(t)`, `fog_near(t)`, `fog_far(t)`, `sea_ramp(t)` and `cap_threshold(t)` unchanged, and every new function SHALL be a pure function of its arguments and the constants, with no `Tween`, `Timer` or `TIME`.

### Requirement 30: The deck shot stays exactly as it is (task 16)

**User Story:** As the author, I want the deck shot to look and behave as in `e55eefd`, so that the change stays in the exterior shot.

#### Acceptance Criteria

1. THE SinkingShot SHALL keep `SEA_SHADER_CODE` byte for byte as in commit `e55eefd`, and THE Exterior_Shot SHALL use the separate Exterior_Sea_Shader.
2. THE spec SHALL change no line of `deck_shot.gd`, `deck_shot.tscn`, `deck_math.gd` or `rain_layer.gd`.
3. WHEN the Deck_Shot runs `set_time(t)` at any time of the Deck_Fixture, THE Deck_Shot SHALL produce the camera transform, the sea uniforms and the sheet, spray and foam transforms of the Deck_Fixture within 1e-5.
4. THE Deck_Shot SHALL keep its triangle table (394) and its eight groups.

### Requirement 31: Breaking waves wash over the ship (task 16)

**User Story:** As a player, I want white-crested waves to roll over the decks from about 10 s, so that the sea visibly takes the ship.

#### Acceptance Criteria

1. THE SinkingMath SHALL define `BREAK_HIT_S` as three increasing times, the first from 10.0 s to 11.0 s and the last at most `UNDERWATER_S` minus 1.5 s, and SHALL define every Breaker height, speed, length and window as a constant.
2. THE SinkingMath SHALL return a Breaker life `breaker_life(k, t)` in [0.0, 1.0] that is 0.0 outside `BREAK_HIT_S[k]` plus or minus `BREAK_WINDOW_S` (1.5 s) and 1.0 at `BREAK_HIT_S[k]`.
3. THE SinkingMath SHALL return a Breaker centre `breaker_centre_a(k, t)` that rises with `t` at `BREAK_SPEED_MPS` and is 0.0 (the ship axis) at `BREAK_HIT_S[k]`.
4. WHEN a Breaker life is above 0.0, THE SinkingShot SHALL draw that Breaker's six quads along its crest line within `BREAK_HALF_WIDTH_M` of the View_Axis, and WHEN a Breaker life is 0.0, THE SinkingShot SHALL scale its quads to at most 0.001.
5. WHEN the Shot_Clock equals `BREAK_HIT_S[k]`, THE SinkingMath SHALL place the Breaker crest `breaker_crest_y(k, t)` above both the drawn sea at its centre and the main deck height `main_deck_y(t)`, so that the crest sweeps over the deck.
6. THE SinkingMath SHALL add each Breaker to `sea_mesh_height` as a hump of height `BREAK_HEIGHT_M[k]` times the Breaker life, so that the curl quads ride on a raised sea.
7. WHILE a Wash life is above 0.0, THE SinkingShot SHALL draw the two Wash quads of that Breaker behind its crest, at least `FOAM_LIFT_M` above the higher of `sea_mesh_height` and `main_deck_y(t)`, and the Wash life SHALL last at least 1.0 s after the hit, so that foam stays behind.
8. THE Foam_Shader SHALL draw each fragment of a Breaker, Wash, Hull_Spray or foam quad either fully opaque in the foam colour or discarded, from a cell pattern of `FOAM_CELL_M` (0.25 m) in world space, with no alpha value between 0.0 and 1.0 and no smoothstep.
9. THE SinkingMath SHALL provide `foam_cell_on(p, t, coverage)`, the mirror of the Foam_Shader cell rule, and the fraction of cells it turns on SHALL lie within 0.1 of `coverage` over any 40 by 40 cell patch.

### Requirement 32: Spray up the hull when a crest hits (task 16)

**User Story:** As a player, I want spray to burst up the side of the hull when a wave hits her, so that each hit lands.

#### Acceptance Criteria

1. THE SinkingMath SHALL return a Hull_Spray scale `spray_burst_scale(i, t)` that is above 0.0 only within `SPRAY_LIFE_S` (0.8 s) after `BREAK_HIT_S[k] + SPRAY_DELAY_S` for some `k`, and 0.0 at every other time.
2. THE SinkingMath SHALL return a Hull_Spray position `spray_burst_position(i, t)` on the camera side of the hull (ship frame `z` at least `SHIP_BEAM_M / 2`) that rises with the age of the burst.
3. THE SinkingShot SHALL draw the Hull_Spray as `SPRAY_BURST_COUNT` (6) quads of one `MultiMesh` turned toward the camera, with the Foam_Shader.

### Requirement 33: The ship goes under a crest (task 16)

**User Story:** As a player, I want the crests to hide and show the hull and a last wave to close over her, so that she disappears under the sea and not into a flat surface.

#### Acceptance Criteria

1. FOR ALL Sample_Clock times in [11.0 s, 14.5 s), THE SinkingMath SHALL hide the Lower_Half_Point at between 25 percent and 85 percent of the samples, and the hidden state SHALL change at least 4 times in that window.
2. THE SinkingMath SHALL have a time `t_close` in [14.0 s, 16.0 s] such that, for every Sample_Clock time from `t_close` to `UNDERWATER_S`, all four Hull_Top_Corners are hidden.
3. WHEN the Shot_Clock equals `SINK_START_S`, THE SinkingMath SHALL leave at least one Hull_Top_Corner visible.
4. THE SinkingMath SHALL return a Final_Surge height `surge_height(r, t)` that is 0.0 up to `SURGE_START_S`, never decreases in `t`, is at most `SURGE_HEIGHT_M` (3.0 m), and is 0.0 at a distance `r` of `SURGE_R1_M` (30 m) or more from the ship axis.
5. THE SinkingMath SHALL compute Sight_Clearance, the Lower_Half_Point and the Hull_Top_Corners as pure functions, so that the tests measure the hiding from the same functions the picture uses.

### Requirement 34: Triangle budget of the exterior shot (task 16)

**User Story:** As a developer, I want the new water paid for by triangles the camera does not see, so that the shot stays inside the 800 cap.

This requirement supersedes the 792 total of Requirement 25.8, the seven cliff boxes of Requirement 20.25 and the 10 to 20 village lights of Requirement 20.26.

#### Acceptance Criteria

1. THE SinkingShot SHALL keep `MAX_TRIANGLES` at 800 and SHALL keep the Exterior_Budget at or below 800 at every time of the shot.
2. THE SinkingShot SHALL report sixteen groups in `triangle_counts()`: the thirteen existing groups and `breakers`, `wash` and `hull_spray`, with the counts of the design table (total 786).
3. THE SinkingShot SHALL build the funnel and the five city columns with `rings = 0`, which keeps their shape and removes 12 triangles each.
4. THE SinkingShot SHALL keep only the five window quads per deck on the camera side of the ship (ship frame `z` above 0.0), because the back-face culling of `ps1_surface` never draws the far-side quads for a camera at `z` of 16 m or more.
5. THE SinkingShot SHALL build each of the four cliff stacks as one box whose top is at the height of the old stack top, and SHALL place `VILLAGE_COUNT` (8) village lights, two on the top edge of each box.
6. THE test suite SHALL replace every existing test that asserts an old group count, the 792 total, the 13 group count, the 6 by 6 sea plane, the horizon quad, seven cliff boxes, ten windows per deck or 10 to 20 village lights, one for one, as the design table lists, and no replaced assertion SHALL be weakened.

### Requirement 35: Sound unchanged (task 16)

**User Story:** As the author, I want the sound to stay as it is, so that the mix stays under its peak limit.

#### Acceptance Criteria

1. THE spec SHALL change no level, no constant and no function of `prologue_sound.gd` and `prologue_audio.gd`, no `.ogg` file, no `.import` file, `mix_prologue.py`, `process_prologue_audio.py` and `game/tests/fixtures/prologue_mix_levels.json`.
2. THE spec SHALL add no crash cue, and THE design SHALL record the measured reason.
3. THE test `test_measured_worst_case_mix_peak_is_at_most_minus_1_dbfs` SHALL still pass with `MIX_PEAK_DBFS` at -1.34, and `test_fixture_equals_the_levels_and_base_db_of_the_game` SHALL still pass with the committed fixture.
4. WHEN task 16 re-runs `tools/audio/mix_prologue.py` without `--write`, THE script SHALL exit with code 0 and report a worst case at or below -1.0 dBFS.

### Requirement 36: Tests, contact sheet, docs and publication for change request 3 (task 16)

**User Story:** As the author, I want the new sea tested, looked at in rendered frames and republished, so that the live build matches the spec.

#### Acceptance Criteria

1. THE test suite SHALL cover: the swell amplitude and Horizon_Waviness rising from 8.0 s to 16.0 s, the Breakers over the deck from about 10 s, the ship hidden by a crest before `UNDERWATER_S` as defined in Requirement 33, the Exterior_Budget at or below 800, the Mix_Peak at or below -1.0 dBFS, and the Deck_Shot equal to the Deck_Fixture.
2. THE property tests SHALL use the gdUnit4 fuzzers with the seed 42 and at least 500 iterations, and each SHALL be tagged `# Feature: prologue-sound, Property N: <text>`.
3. THE Agent SHALL render a contact sheet in a windowed `opengl3` run outside the repository, with the fog set for each frame, at 8, 9, 10, 11, 12, 13, 14, 15, 15.5 and 16 s plus the context frames 6.0, 7.5, 16.5 and 18.0 s, SHALL report the path and the mean luminance of each frame, and SHALL say nothing about how the frames look.
4. THE Agent SHALL re-export the web build, scan the pack, and record the sizes and the growth against the previous publication (pck 985,800 bytes, total 38.94 MB, zip 10.47 MB).
5. THE Orchestrator SHALL run `tools/publish_web.ps1` from a clean tree, and THE Agent SHALL push `feature/prologue-sound` with an explicit refspec and fast-forward `gh-pages` with an explicit refspec, never push `main`, use no force and open no pull request.
6. THE docs (`docs/web-build.md`, `docs/progress.md`, `docs/kiro-usage.md`) SHALL record the change, SHALL state that the Chrome check of the new sea is NOT VERIFIED and that Firefox is NOT VERIFIED (deferred by the user, not tested yet), and SHALL contain no email address.
7. THE spec SHALL leave `product.md` and `game/addons/` unchanged.

## Out of Scope

- Sound for Days 2 to 7 and for the outside map (roadmap only).
- A change to the Day 1 sounds, the Day 1 mix or `AudioManager`.
- Bus effects, ducking and runtime filters (the web build cannot use them).
- An in-game credits screen.
- A change to the existing Deck_Flicker rate (flagged in the design as a pre-existing risk for the user to decide).
- Music.

## Resolved Decisions

1. **The processing script is committed** at `tools/audio/process_prologue_audio.py` with a pinned `requirements.txt`, because it holds no secret and makes the audio reproducible. The Source_Files are not committed (`audio_src/` is ignored). A reader without the sources can still run `--selftest`.
2. **Loudness method.** Loops match the RMS of the mono downmix of `ambience_deep_water.ogg` (-20.1 dBFS, measured 2026-12-01 with numpy). One-shots match the peak of `hull_groan_01.ogg` (-3.3 dBFS). The tolerance is 1.5 dB for loops and 1.0 dB for one-shots. Final in-game balance comes from the Level constants, tuned by ear by the user.
3. **The rain loop is 3.0 s.** The rain-only tail of the thunder file is only about 3.8 s long. A 3.0 s loop repeats audibly; this is recorded as a risk and masked by the waves loop.
4. **The thunder file is positioned by the script** so the crack lies 1.0 s into `prologue_thunder.ogg`. That makes the start time exactly 4.0 s, with no per-file offset in game code.
5. **Players live in a `PrologueAudio` node** owned by the Prologue, using the existing `Ambience` and `SFX` buses. No `AudioManager` change.
6. **The groan is played by `PrologueAudio`**, because `AudioManager.play_hull_groan()` needs a running manager. `play_hull_groan()` stays for its own tests.
7. **`SinkingMath.lightning(t)` and `rain_strength(t)`** live in `SinkingMath` beside `deck_light(deck, t)`, so the visual timeline has one home. `PrologueSound.levels(t)` holds the audio timeline.
8. **The rain is a 2D layer inside the shot's `SubViewport`**, so it is drawn at 320 x 240 and goes through the PS1 post pass. It costs no triangle.
9. **The flash touches the sky colour and the fog colour only.** The Deck_Flicker touches only the window materials. Both start at 5.0 s on purpose, as one storm moment; they share no value.
10. **Photosensitivity rule:** at most two Flashes in total and in any 1.0 s window (the web accessibility guideline allows up to three per second). This is a design limit, not a certified test; no Harding test was run.
11. **The shot copies its `Environment`** in `_ready()`, because a scene sub-resource is shared by all instances and a skip during the flash would leave the shared sky bright.
12. **Skip behaviour:** the PrologueAudio stops first, then the Day1_Audio starts at the Corridor_Reveal in the same call chain.
13. **`began` stays** as a signal on the Prologue (a harmless public signal); Day1Scene no longer connects it.
14. **Credits:** one row per source file; the thunder file yields two outputs and gets one row with the exact required text. No in-game credits list exists, so none is added.
15. **Seed 42, 500 iterations** for every property test, as in the other specs.
16. **The exterior sea gets its own shader string (task 16).** `SEA_SHADER_CODE` is shared with the Deck_Shot. Keeping it byte for byte and giving the exterior a separate string proves the deck is unchanged by string equality, keeps `test_deck_shot.gd` valid as it is, and costs the deck no extra vertex work. Default-off uniforms in one shared string were rejected: one wrong default would change the deck, and only a picture check would show it.
17. **No crash one-shot (task 16).** It is not cheap. See "Sound (task 16)" in the design for the measurement.
18. **The Exterior_Budget stays a total of all nodes (task 16).** The underwater-only parts (the city and the bubbles) are counted with the surface parts, as before. A per-phase budget would be easier to meet but is a different rule from the one the tests assert; the triangles are freed instead.
