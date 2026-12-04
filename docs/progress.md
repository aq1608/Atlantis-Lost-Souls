# Progress log

## Session 2026-11-14

### Project setup
- Created the steering files, AGENTS.md, hooks, and MCP config (Godot MCP enabled, Blender disabled).
- Installed gdUnit4 v6.2.3 into game/addons/gdUnit4 and gdtoolkit (gdformat/gdlint).
- Repo: main at the baseline commit; all work on feature/project-setup. MIT LICENSE and Godot .gitignore added.

### Spec 1: ps1-renderer-core (COMPLETE)
- Per-surface PS1 quirks on a test cube: vertex jitter, texture warping, nearest filtering, depth fog, Gouraud lighting.
- Added the addon plugin.cfg, PS1Settings resource, a test cube demo (keys 1/2/3 toggle snap/affine/fog live), and a gdUnit4 property suite.
- Closed the snap_ndc non-positive-resolution gap. Verified by eye in Godot 4.7.2 Compatibility.

### Spec 2: ps1-post-process (COMPLETE)
- Full-screen post pass: 320x240 SubViewport render, 15-bit (32-level) quantize, 4x4 Bayer dither before quantize, nearest upscale + letterbox.
- New: ps1_post.gdshader, PS1Viewport two-SubViewport node, PS1Math quantize/bayer_threshold/dither, PS1Settings post fields, a demo (keys 4/5/6 toggle post/quant/dither; the demo owns one PS1Settings and handles all six keys).
- Test suite at 36 tests, 0 failures. Quantize rounds with floor(x+0.5); parity tested against a float32 reference with a near-boundary carve-out.
- Known/authentic behaviors: flat colors between quant levels show a static dither dot pattern; non-integer window scales give uneven block sizes (exact blocks only at integer multiples).

### Next
- Spec 3: first-person-controller (per the brief schedule): player walks a gray box room through the PS1 renderer.
- Housekeeping: open a PR from feature/project-setup into main.

## Session 2026-11-17

### Spec 3: first-person-controller (COMPLETE)
- First game-side feature. Consumes the finished ps1_resurrect addon unchanged (no addon edits, no game symbols inside the addon).
- Player: first-person CharacterBody3D. Camera-relative WASD at 2.5 m/s, sprint 4.0, gravity + wall collision, mouse-look with pitch clamped to +/-85 degrees, a decoupled `footstep` signal emitted every 0.5 s (accumulator resets on stop).
- PlayerMath pure module (`direction`/`clamp_pitch`/`footstep_accumulate`) with a gdUnit4 property suite (fixed seed, 500+ iterations), mirroring the ps1_math pattern.
- Gray box room (10x3x10, subdivided surfaces for affine warp, collision, ps1_surface material, one light) rendered through PS1Viewport at 320x240.
- Input split to work around a SubViewport quirk: movement polled via the Input singleton; mouse-look forwarded from the top-level scene's `_input` (PS1Viewport's full-window Controls consume events before `_unhandled_input`). Click-to-capture, Esc releases.
- Eye-check passed: fixed camera eye-height to y=0.7 on Camera3D (1.6 m eye line) and swapped the room texture to a generated gray_box_albedo.png.
- Test suite at 45 tests, 0 failures. All 34 tasks complete. Committed in focused commits (player, level+input, tests, docs).

### Next
- Spec 4: flashlight (per the brief schedule, 18-20 Nov): toggle, flicker, and battery drain with tests passing. Likely a SpotLight3D on the player camera, toggled through an Input Map action, with pure testable math (battery never below 0, never increases while the light is on).
- Housekeeping (unchanged): open a PR from feature/project-setup into main.

## Session 2026-11-18

### Spec 4: flashlight (COMPLETE)
- Game-side feature on top of the finished PS1 addon and the unchanged first-person-controller Player (no addon edits, no game symbols in the addon, player.gd untouched).
- FlashlightMath pure module (clamped drain + deterministic tick-based flicker: quadratic dip chance, linear dip depth, bounded so dips never reach pure black for photosensitivity). Mirrors the PlayerMath/ps1_math pattern.
- Flashlight node: toggle via the flashlight_toggle Input Map action (key F), battery drains only while ON and auto-offs at empty (no recharge), tick-based flicker that worsens toward empty, a decoupled toggled(is_on) signal. SpotLight3D + Flashlight node mounted under the Player's PitchPivot so the beam follows the camera and renders through PS1Viewport.
- gdUnit4 property suite (seed 42, 500+ iters): battery never below 0, never increases while ON, flicker in [0,1], dips deeper and more frequent at low battery, purity/determinism. Plus a headless smoke test driving the real Input Map toggle path (toggle, auto-off, empty-battery gating).
- One bug caught during scene-load and fixed: FlashlightMath flicker locals (tick/raw/noise) inferred as Variant under warnings-as-errors; annotated explicit float.
- Eye-check passed (dark scratch room, 20 s battery): beam tracks yaw+pitch exactly through PS1, F toggles both ways with one signal each, flicker calm at full (~2 dips/s) ramping to ~6 dips/s near empty, auto-off at 19.97 s with toggled(false), F at empty is a no-op. Test suite at 55 tests, 0 failures. All 26 tasks complete. Committed in three focused commits (math+tests, node+scene+input+smoke, spec+docs).

### Next
- Spec 5 per the brief schedule (the stalker enemy / clue, or audio; check kiro-brief.md for the next dated item).
- Housekeeping (unchanged): open a PR from feature/project-setup into main.


## Session 2026-11-20

### Spec 5: sunken-ship-day-1 (COMPLETE)
- First story content. Consumes the ps1_resurrect addon, the first-person-controller Player and the flashlight unchanged (no addon edits, player.gd and flashlight.gd untouched).
- Level: ~90 m main route plus three side rooms, built from segmented subdivided meshes (CSGBox3D cannot be subdivided, so it is not used for visible surfaces) with the addon's ps1_surface material. Per-segment lights keep each mesh under the Compatibility renderer's 8-lights limit. Dim ambient (0.2) so the route is finishable with the flashlight dead while the beam still reads. Inert stalker placeholder marker only; no enemy behaviour.
- Clue: a crew distress note in the Crew Room, read with the new interact action (E). Targeting uses the pure InteractMath.is_targetable (distance and angle, no physics raycast): range 2.0 m, 35 degrees. E opens, closes and reopens it, and the player can move while it is open. Clue text uses the Doggerland/Atlantis article as background atmosphere only (paraphrased).
- Ending: clue-gated. Reaching the exit without the clue shows a nudge. With the clue, a "6 days remain" screen fades in once, the Player is disabled via process_mode, the cursor is released and click-to-capture is blocked. Enter restarts the scene with state reset.
- GameState autoload (first of the two allowed): thin, with reset(), delegating rules to the pure GameStateLogic (can_end, mark_clue_found, default_state).
- day1_player.tscn instances player.tscn and overrides the Flashlight's battery_full_seconds to 360 s so the value is present before the Flashlight's _ready copies it.
- HUD on a CanvasLayer above PS1Viewport so clue text and the ending stay legible at native resolution instead of going through the 320x240 pipeline.
- Tests: exhaustive 4-case truth table for can_end; four behavioural properties for is_targetable (seed 42, 500 iterations: ahead and in range, behind, beyond range, rotation invariance); mark_clue_found purity; headless smoke test (clean load, battery override, no-clue exit, ending fires once and stops input, real interact press). Suite is 69 tests, 0 failures, 0 orphans.
- Bugs caught while executing: (1) class_name GameState clashed with the autoload name ("hides an autoload singleton") and the script did not compile, so the class_name was removed and design.md/tasks.md corrected; (2) the SpawnPoint faced -X (measured), toward the start wall, so its transform was fixed and the yaw is now computed from the spawn's forward vector; (3) the scene used window-focus notifications instead of the application-focus ones fp_scene uses, which matters for the web build.
- Eye-check passed (user): spawn faces +X; no light popping on the flashlight-off walk (max 0.6-point step); clue prompt in at 1.95 m and 33 degrees, out at 2.1 m and 37 degrees; no snags from spawn to exit (32.9 s); ending fires once with a 3 s fade; keys 1-6 toggle and restore. The clue note was nearly invisible, so it now has a pale paper material and a small warm lamp above it.
- Committed in four commits (pure logic + tests, autoload + input, level/scene/HUD/smoke test, spec + docs).

### Known gaps and decisions for later
- Route brightness averages 4-7% with the flashlight off. If it is too dark on a laptop screen, raise ambient_light_energy in day1_level.tscn from 0.2 toward 0.3 and lower the corridor omni energy a little so the beam still reads.
- Side rooms are empty, so a first run takes roughly 2-4 minutes, short of the 5-10 minute target. Needs content (props, a second reason to explore) or a longer route; that is a level-content decision, not a code bug.
- The ending screen has no restart hint label; Enter restarts but nothing tells the player.

### Next
- Spec 6: audio-atmosphere (23-25 Nov): ambience, dripping water, footsteps per surface type. The Player already emits a footstep signal; this spec adds the second allowed autoload, AudioManager.
- Housekeeping (unchanged): open a PR from feature/project-setup into main.

## Session 2026-11-23

### Spec 6: audio-atmosphere (BUILT, listening check and web check still open)
- Design decision: the player is a ghost (product.md), so the player makes no footsteps and per-surface footsteps were dropped. The stalker's footsteps are the only footsteps in the game, played as a 3D positional sound. The flashlight is called the "soul-light" or "lantern" in player-facing text; code names are unchanged.
- AudioManager is the second and last autoload (no class_name, which would clash with the autoload name). It is idle until the Day-1 scene calls reset() then start(), owns all timers, has four cue slots, buses Ambience and SFX with no bus effects (web Sample playback does not support them), ResourceLoader.exists() before load(), a cap of 6 positional players, and fades Ambience and SFX (not Master) over Day1Hud.ENDING_FADE_SECONDS at the ending.
- Pure AudioLogic (next_interval, step_interval) with gdUnit4 property tests (seed 42, 500 iterations) and truth tables. Smoke suite test_audio_smoke.gd (31 cases) includes a simulated restart that frees and re-instantiates the Day-1 scene, because reload_current_scene() would reload the gdUnit4 runner.
- Four real CC0 sounds are in game/lost_souls/audio/ with effects baked in offline, credited per file in CREDITS.md. The ambience has loop=true in its .ogg.import file; the other three have loop=false. The four .ogg.import files are committed with the .uid files.
- Suite is 114 tests, 0 failures, 0 orphans.
- Bug caught by the checkpoint: reset() crashed after the Day-1 scene was freed (the Enter-restart path) because a freed emitter was passed to a typed Object parameter. The emitter caches and the liveness check are now untyped.

### Not verified (do not treat as passed)
- Web build: no export_presets.cfg exists and no web export templates are installed, so the browser behaviour is untested. Still open: whether Sample playback pans 3D sound in the browser (fallback: stream playback on the five 3D emitters), and whether audio starts after the first click.
- Listening check (Task 10): not done yet. Level estimates only, not heard: measured over 0.3 s the loudest moments are stalker step -15 dB, ambience -17 dB, hull groan -16.5 dB, drip -21 dB. The stalker emitter is about 22 m from the Atrium trigger; with unit_size 6 the steps are estimated at about -11 dB there, which may sit under the ambience. If too quiet, raise StalkerStepEmitter unit_size (about 12) or move it closer to the Atrium. If they startle, lower its volume_db. Never edit the .ogg, because the effects are baked in.
- Drips: the Atrium is deliberately the quietest area (nearest drip about 10 m from its centre). Noted in design.md so it is not filed as a bug.

### Later
- reset() sets Master back to the default, so the future volume slider in the quirk-toggle menu must re-apply the player's saved level after every restart (or Requirement 2.6 must change). FIXED in spec 8 (quirk-toggle-menu): Day1Scene re-applies the saved volume after every audio restart.

### Next
- Do the listening check, then run the final checkpoint (Task 12).
- Spec 7: stalker-enemy (25-28 Nov). It reuses the AudioManager footstep cadence (set_stalker_speed) and the StalkerStepEmitter.
- Housekeeping (unchanged): open a PR from feature/project-setup into main.

### Audio blocker found by the recorded mix check (fixed in code, not yet re-measured)
- Blocker: every AudioStreamPlayer3D was silent in Day 1 (drips and stalker steps about -93 dB). The scene renders inside PS1Viewport SubViewportA, and a SubViewport has audio_listener_enable_3d off by default, so no 3D listener existed. The 114 tests passed because they only check playing and play_count, not what reaches the mix.
- Fix: day1_scene.gd now sets audio_listener_enable_3d on content_root() after mounting (game-side, so the addon stays unchanged). Smoke case 20 asserts the setting and that a current Camera3D exists. Suite is 115 tests, 0 failures. The new test does not measure audible output; the recorded mix check has to be re-run to confirm the -93 dB result is gone.
- Measured with the listener on (ambience muted, loudest 0.3 s): ambience bed about -19 dB, drip 3.6 m away -36 dB, stalker step from the Atrium -36 dB at unit_size 6 and -28 dB at unit_size 15. Both sit 10 to 17 dB under the ambience. Confirmed fine: 6 steps 1.33 s apart and once per run; groans at 21 s and 63 s in a 100 s run, about 4 dB over the ambience; no measurable seam at the 80.6 s loop point.
- Suggested starting point, NOT applied (waiting for the headphone check): stalker unit_size 15 plus volume_db +4, drip unit_size 4.
- Still open: headphone check for panning and final levels; web build (no export preset or templates yet).

### Audio tuning from the headphone check (applied, needs a second listen)
- User headphone check agreed with the recorded measurements: the stalker steps were too quiet and the hull groan too loud. No complaints about the drips, the loop seam or the groan timing.
- Groan: GroanPlayer volume_db is now -10.0 (constant GROAN_VOLUME_DB in audio_manager.gd). Measured before: about 20 dB(A) over the ambience, peaking at -1.3 dBFS. The SFX bus is untouched because the stalker steps share it.
- Steps: StalkerStepEmitter volume_db is now 6.0 in day1_level.tscn, with unit_size kept at 6 and max_distance 40. Measured before: about level with the ambience from the Atrium. This replaces the earlier suggestion of unit_size 15 plus volume_db +4 for the stalker; drip unit_size stays 2.
- Smoke case 21 asserts the groan player level and the stalker emitter's volume_db and unit_size. Suite is 116 tests, 0 failures.
- Still open: a second listen after this change, then the final checkpoint (Task 12); web build unverified (preset added in spec 9; still unverified in a browser).

### Second listen (user, headphones)
- Groan accepted: GroanPlayer stays at -10 dB (GROAN_VOLUME_DB).
- Stalker steps were still too quiet: only one or two of the six were heard, because the early, distant steps were lost under the ambience. StalkerStepEmitter volume_db raised from 6.0 to 12.0 (unit_size kept at 6, max_distance 40). The change is linear, so the Atrium step should land around -30.5 dB(A): about 11 dB over the ambience and still under the groan (about -27). This is an estimate from the earlier recording, not a new measurement.
- Two-hit "ti-tak" step is in (committed earlier). Note: the file is 1.64 s but steps come every 1.33 s, so each step restarts the player and cuts the previous echo tail; listen for an abrupt cut.
- Smoke case 21 expects volume_db 12.0. Suite is 116 tests, 0 failures.
- Next: a third listen for the steps only (can you now hear all six?). Then Task 12 (final checkpoint). Web build still unverified (preset added in spec 9; still unverified in a browser).

### Audio sign-off (user, third listen)
- Stalker steps are fine at StalkerStepEmitter volume_db 12.0 (unit_size 6, max_distance 40). The groan was accepted on the second listen and stays at -10 dB. The audio is signed off by the user.
- Recorded check (Godot Movie Maker, commit bb49ec3): the six steps are each about -30.8 dB(A) against -41.6 for the ambience, with a peak of -9.4 dBFS. All 116 tests pass.
- Still not verified: the web build (no export preset or templates yet): 3D panning in the browser and audio starting after the first click. Update: checked in real Chrome (see docs/web-build.md); Firefox deferred.
- Handled in spec 8 (quirk-toggle-menu): Day1Scene re-applies the saved volume after every reset(). Only a reload_current_scene() restart starts at the default volume.

## Session 2026-11-27

### Spec 7: stalker-enemy (BUILT and playtested by script, eye-and-ear check still open)
- Branch: feature/stalker-enemy (created at the commit that held the first nine stalker commits; feature/project-setup still points at that same commit, so it also carries them). Nothing is pushed.
- Flow: the player reads the note and closes it; the chase starts 2.0 s later or when the player leaves the Crew Room; the stalker spawns at Spawn_B1 and chases at 4.0 m/s along the corridors; lit for 0.75 s it vanishes and reappears 3 s later behind the player (15 m or more away); within 1.2 m it catches (1 s fade to black with the audio, then the scene restarts). Closing the exit door is the escape: clue found, player beyond x 82.5, not caught, a catch in the same frame wins. Close plays door_close at 0.4 s and door_bang at 1.6 s, and the unchanged ending starts at 2.0 s. All timers are counted with delta.
- Pure StalkerLogic with property tests (seed 42, 500+ iterations; the steering property "always relocates within 1 second of continuous light" holds), a 25-pair state table and a 96-case door-rule table. Smoke suites test_stalker_smoke, test_stalker_door_smoke and a shared stalker_smoke_base. The one allowed audio_manager.gd edit added the door_close and door_bang cues.
- Door: its own interact range DOOR_RANGE_M = 4.0 (the clue keeps 2.0). Visuals (Req 17): the open slab lifts 2.5 m (bottom edge y 2.5), a yellow and black hazard band, a rusted frame (visual only, 2.0 m opening) and a dim red lamp above the door.
- Suite: 217 tests, 0 failures, 0 orphans.

### Playtest notes (scripted autoplay, user)
- Full run works with no errors: chase starts after the note is closed, stalker spawns at B1, door closes, close sound and bang play, then the ending.
- Door reach: prompt and close worked from x 84.2, so the 4.0 m range works.
- Pacing: sprint (4.0) equals the chase speed, so a sprinting player keeps the head start and only stopping or walking (2.5) loses ground. The autoplay stopped twice to look back (about 5 s in total) and the stalker was 4.2 m behind when the door was pressed. A player who stares at it will be caught, which seems intended. No change requested.
- Test tooling only: Input.action_press("interact") from a SceneTree -s script was not picked up by is_action_just_pressed; the autoplay called _handle_interact_press and _try_close_door directly. Not a game bug.

### Not yet judged by eye and ear (do not treat as passed)
- Red lamp visibility. The surface shader fogs fully at 15 m (fog_far), so a lamp on the door can only show on surfaces within 15 m of the camera: from x 60 the door is about 22 m away and is hidden by the fog whatever the lamp's range. A larger range (8 to 10 m) would spread the red tint onto the corridor floor and walls nearer the door (x 72 to 82); it will not make the door visible from x 60. omni_range stays 5.0 until the user has looked.
- Stalker footsteps at 0.40 s against the +12 dB step level; the door sounds at 0 dB and +6 dB; the bang's echo fading out with the ending screen.
- The catch: the 1 s fade to black and the restart.
- Relocation: it reappears 26 to 61 m back; check the chase still feels tense after lighting it.
- Wall clipping: in the Crew Room the stalker heads straight at the player; check the corner of the x 57 doorway when the player is off to one side in Corridor C.

### Known issues and open items
- Door slab is 0.3 m thick (x 81.85 to 82.15) but DOOR_CLEARANCE_M = 0.5 assumes a thinner slab: a player at x 82.51 has the capsule edge at 82.11, about 0.04 m inside the slab. Visual only (no collision). DOOR_CLEARANCE_M = 0.6 would fix it, but it changes the door rule and its truth-table positions; the user decides.
- The lamp has no bulb mesh, so it shows as red light on the door end, not a point of light.
- Web build still not verified (no export preset or web export templates): the red lamp, 3D panning and audio start after the first click. Update: checked in real Chrome (see docs/web-build.md); Firefox deferred.
- reset() sets Master back to the default, so the future volume slider in the quirk-toggle menu must re-apply the player's saved level after every restart. FIXED in spec 8 (quirk-toggle-menu): Day1Scene re-applies the saved volume after every audio restart.
- One full-suite run during task 9.5 reported 141 tests instead of about 155; later runs gave 150 and 208 with no suite missing. Cause not found.

### Next
- User does the eye-and-ear pass (task 14); then the final checkpoint (task 17).
- Spec 8: quirk-toggle-menu (28 to 29 Nov): an in-game menu that turns each quirk on and off live. Then web-export-and-addon-release.
- Housekeeping (unchanged): open a PR.

## Session 2026-11-29

### Spec: ship-dressing (BUILT, eye check still open)
- Branch: feature/ship-dressing. It is pushed to origin/feature/ship-dressing at c1f622c, which was 11 commits ahead of f97d4df before that push. Later commits are local until pushed. The spec change-request commit is de6ceb8.
- Corridors are dressed with a riveted ship material, 47 ribs, pipes, thresholds with header strips and 5 lamps.
- One EXIT sign only (Sign_Exit_77, at x 77). It is tilted 35 degrees with the east end down (the change requests of tasks 12 and 13).
- 13 draw calls (A 4, B 4, C 5).
- Seam fix (commit aed17b8) was kept by the user.
- Suite is 276 tests, 0 failures.

### Not verified (do not treat as passed)
- Eye check (task 9): still open for the user.
- Web build: still unverified (no export preset or web export templates yet); preset added in spec 9; still unverified in a browser.

### Next
- User does the eye check (task 9); then the final checkpoint (task 11).
- Housekeeping (unchanged): open a PR.
## Session 2026-11-29
### Spec 8: quirk-toggle-menu (BUILT, eye-and-ear check still open)
- Branch: feature/quirk-toggle-menu. It is local only and not pushed yet.
- Tab opens a panel (Day1QuirkPanel) with six quirk rows (ON/OFF state and a one-line hardware cause each; the Post-process row reads "master switch for banding and dither") and a master volume slider. Tab again closes it. A 5 s hint ("Tab: PS1 settings") shows at scene start.
- Pause uses process_mode (INHERIT, PAUSABLE, ALWAYS, WHEN_PAUSED or DISABLED) on the Player and the Stalker, not get_tree().paused.
- Rows and keys 1-6 both go through Day1Scene.set_quirk.
- The saved volume is re-applied after every AudioManager.reset(), which closes the audio-atmosphere known issue (reset() sets Master back to the default). Only a reload_current_scene() restart starts at the default volume.
- No addon change (git diff main -- game/addons is empty). Tests added; suite is 315 tests (276 baseline + 39), 0 failures, 0 errors, 0 orphans.
- Panel layout fix: a user-found bug at 1152x648. The Panel was 300x220 with a 500 px Rows minimum, so text spilled out and the volume row overlapped Dithering. The panel is now a 680x284 container layout. New test_quirk_panel_layout.gd checks it.
### Guard fixes
- Keys 1-6 stay live while the panel is open.
- The panel cannot open during the ending, after a catch, or while the door is closing.
- The chase countdown is frozen while the panel is open.
- Tab calls set_input_as_handled, and the row buttons and the slider use FOCUS_NONE.
### Not verified (do not treat as passed)
- Eye check: the HUD layout at the 1152x648 canvas has not been looked at.
- Web check of Tab and pointer lock goes to spec 9 (web-export-and-addon-release). Web build still unverified (preset added in spec 9; still unverified in a browser).
### Next
- User does the eye check; then the final checkpoint.
- Housekeeping (unchanged): push the branch and open a PR.
### Spec 9: web-export-and-addon-release (BUILT; browser checks NOT VERIFIED)
- Web export preset: threads off, editor and test files excluded, Compatibility renderer. Single-threaded, so no COOP/COEP headers are needed.
- tools/ scripts: export_web.ps1, publish_web.ps1, package_addon.ps1, addon_smoke.ps1.
- First real export: exit 0. index.wasm 39,514,754 B, index.pck 552,220 B, total 38.53 MB (budget 50 MB). Itch zip 10.10 MB (provisional budget 15 MB). 10 files.
- Pack scan clean. It found one project.binary editor_plugins entry for gdUnit4, which is ignored on purpose.
- Local HTTP check OK: all four files answered, and there were no COOP/COEP headers (single-thread).
- gh-pages: a local orphan branch holds only the 10 export files (two commits, see below). The push is done by task 11.6; the user enables GitHub Pages.
- Addon: PS1Globals registers the 12 shader globals when the plugin is enabled (drop-in fix). plugin.cfg is 1.0.0, author aq1608. LICENSE and CHANGELOG added, README rewritten. Package zip has 31 entries (24,520 bytes).
- Addon smoke: headless OK; windowed OpenGL3 OK on this machine only.
- Root README created with a Play link placeholder (not live).
- Suite is 359 tests (315 + 44), 0 failures.
- Bugs found by running the scripts: the GUI-subsystem Godot exe returns immediately (fixed with Start-Process -Wait); a pack scan false positive; a publish script 8.3 short-path bug (fixed).
- Housekeeping update: LICENSE copyright holder is now aq1608.
#### Blocker found and fixed
- `run/main_scene` was missing from `project.godot`, so the exported page showed "no main scene defined". It was found by serving gh-pages locally. The first gh-pages commit (source 030f268) could not start.
- Fix: one line in `project.godot`, plus `game/tests/test_main_scene.gd` (6 new tests) and an exit 8 guard in `tools/export_web.ps1`. Re-exported: pack scan clean, pck 552,396 B, total 38.53 MB, zip 10.10 MB. gh-pages was republished (2nd commit, source 888d10d). It stays local until task 11.6 pushes it; Pages must be enabled by the user, and no live URL is claimed.
- Claude's partial check in a Chromium-based in-app browser (local server, scratch export with the fix): loads, renders, Tab opens the panel, key 3 toggles fog. Pointer lock and audio not verified (that browser refuses pointer lock).
- The startup capture attempt logs a pointer-lock error before the first click (harmless, expected without a user gesture). The user must check that the first click still captures the mouse in real Chrome and Firefox.
- The feature branch was already on origin at f42ce83.
- Suite: expected 365 (359 + 6 new main-scene tests), confirmed in 11.6.
### Not verified (do not treat as passed)
- Any browser result (Chrome, Firefox). Update: Chrome passed in full in real Chrome (see docs/web-build.md); Firefox deferred by the user.
- 60 fps.
- Audio unlock.
- Pointer lock.
- First click still captures the mouse in real Chrome and Firefox. Update: real Chrome OK (check B); Firefox deferred by the user.
- Tab key behaviour in the browser.
- Shader look under WebGL2.
- GitHub Pages live URL.
- itch.io (optional, not started).
- Held fallbacks, not applied: canvas_items with keep stretch, Tab swallow, audio unlock.
### Next
- User runs the browser checklist in docs/web-build.md.
- gh-pages is pushed by task 11.6; the user enables Pages.
- The v1.0.0 tag is created locally only on 2 Dec, after the checklist passes.
## Session 2026-11-30
### Web audio blocker: bus loop
- Cause: `AudioManager._ensure_buses()` created the Ambience and SFX buses at runtime. In the Web export Godot wired Master back into them, the Web Audio graph looped, and Chromium muted it. The gh-pages build from 888d10d had no sound. Found by Claude on the live gh-pages build.
- Fix: `game/default_bus_layout.tres` defines Ambience and SFX so they exist at startup. No script, scene or project.godot change.
- Tests: 7 new tests in `game/tests/test_audio_bus_layout.gd`. Suite is 372 tests.
- Re-export and pack scan clean. pck 553,444 B, total 38.53 MB, zip 10.11 MB.
- gh-pages republished from affbd23 (second republish). Pushed per task 2.4 of web-audio-bus-layout as normal pushes (gh-pages and feature/web-audio-bus-layout), no force.
- Claude's scratch Web export check (Chromium, not a real-browser check): no loop, output peak about 0.5 instead of 0.0, ambience and stalker steps play, ambience still playing at 94 s.
- Risk to remember: the Web audio graph risk applies to any future runtime-created bus. Define buses in the layout.
- Process note: this fix landed directly on main without a PR (the branch was created from origin/main and tracked it; the exact push path is not confirmed); AGENTS.md requires PRs. The fix stays; from now on feature/* branches are pushed with an explicit refspec and the user opens and merges the PR.
#### Not verified
- Audio in real Chrome and Firefox. Update: real Chrome OK (the user hears it); Firefox deferred by the user.
#### Next
- User checks sound in real Chrome and Firefox (tasks 9 and 10 of web-export-and-addon-release). Update: done in real Chrome; Firefox deferred by the user.
### Spec: controls-help (BUILT; real-browser check NOT VERIFIED)
- `ControlsInfo` is the single source of the controls text (`class_name`, no autoload).
- `Day1ControlsCard` shows on the first start only. A static seen flag on `Day1Scene` tracks it. No card after a catch restart.
- The first left click closes the card and captures the mouse. Tab, 1-6 and Esc are ignored while it is open.
- Player and Stalker process modes are saved and restored. `_process` is frozen while the card is open. The hint starts after the card closes.
- Mouse capture removed from `_ready()`. The startup pointer-lock error on Web should be gone: NOT VERIFIED until checked in real Chrome.
- Tab panel has a Controls line. Panel is 680x308 and fits at 1152x648 and 1024x600.
- Test seam: `show_controls_card`.
- Tests: suite is 409 (372 baseline + 37).
- gh-pages republished from e901d9b. pck 561,484 B, total 38.54 MB, zip 10.10 MB.
- Pushed the feature branch and gh-pages by explicit refspec. Never main.
#### Open point
- After a catch restart there is no card and no `_ready()` capture, so the cursor stays visible until the first click. One extra click on every platform.
#### Not verified
- Card, first-click capture and console in real Chrome.
- Firefox: deferred by the user, not tested yet.
#### Next
- User checks the card, the first-click capture and the console in real Chrome. Firefox later.
- Real-browser web check: Chrome checklist rows A to 18 passed in full in real Chrome, Firefox deferred (not tested yet). Rows C and D (controls card, Tab panel line) are still NOT VERIFIED. Details in docs/web-build.md.
### Spec: prologue (BUILT; real-browser check NOT VERIFIED)
- New files: `PrologueInfo` (texts and timings), `SinkingMath` (pure functions), `SinkingShot` (the 3D shot), `Prologue` (the overlay).
- Stages: title -> sinking shot -> text -> controls card.
- Sinking shot: 8 s, 480 triangles, 5 cliffs, drowned city complete. It runs in a second `PS1Viewport` with its own world.
- Text: five exact lines. The last line is held 3 s, then a DAY 1 fade.
- Skip with a click or Esc from every stage.
- Plays once per session (static flag). Never after a catch restart.
- While it runs, actors and timers are frozen and Tab and 1-6 are ignored.
- `AudioManager.play_hull_groan()` added.
- Audio starts on the title click (Web audio unlock).
- Optional DAY 1 - 7 DAYS REMAIN line (4 s) built. Tests are in `test_day_line.gd`.
- Forbidden real-names test runs over `game/lost_souls`.
- `docs/prologue-references.md` lists references as inspiration only.
- Test seam: `show_prologue`.
- Tests: suite was 507 at checkpoint 7. `test_day_line.gd` adds 8, so 515 expected. The real final count is confirmed in task 11.1.
- gh-pages republished from 35342dc. pck 591,092 B, total 38.57 MB, zip 10.12 MB.
- Pushed the feature branch and gh-pages by explicit refspec. Never main.
#### Known
- The day line keeps counting while the Tab panel is open (same as the hint timer).
#### Not verified
- Prologue in real Chrome and Firefox. Firefox is deferred by the user, not tested yet.
- Frame rate during the sinking shot.
#### Next
- User checks the prologue, the audio unlock and the frame rate in real Chrome. Firefox later.
- Deadline: merged by the evening of 1 Dec, otherwise v1.0.0 ships without it.

#### Capsize rework (task 12.8)
- Five user problems fixed: the ship now capsizes onto its side while sinking, the lights go out at the fast roll, the sea surface, moon strip and horizon are drawn, the bubbles are in world space, and the drowned city is revealed in the last 3 s.
- Moon direction fix applied.
- Timing: `SINKING_S` is 12 s (was 8 s). The hull groan plays at the fast roll.
- Triangles per group (790 of 800):

| Group | Triangles |
|---|---|
| ship | 20 |
| decks | 48 |
| lifeboats | 60 |
| funnel_mast | 48 |
| windows | 80 |
| cliffs | 96 |
| ground | 2 |
| water | 84 |
| village | 28 |
| city | 276 |
| bubbles | 48 |
| total | 790 |

- Render check (`%TEMP%\prologue_smoke2\report.txt`): sea minus sky luminance +0.079 in frame 0; warm pixels 2046 at t4 vs 357 at t6; mean luminance 0.047 at t8 vs 0.074 at t12.
- The render check used a fallback smoke scene (PS1Viewport + SinkingShot with the game's fog colour), because the Prologue scene needs the AudioManager autoload.
- Export: exit 0, pack scan clean, pck 601,652 B, total 38.58 MB, zip 10.13 MB (previous pck 591,092 B, 38.57 MB, 10.12 MB). No forbidden names in `index.pck`.
- Not verified: the shot in real Chrome. Firefox is deferred by the user.
#### Camera and timing pass (task 13)
- Four items: three-quarter camera off the bow on the roll side (superstructure tips toward the camera); list from 2 s with the hull partly above water until 8 s; final drop about 1.7 s; no moon band on the underside of the sea from 9 s. Also 5 stars and cliffs at three distances.
- Ease-out list: roll 5.2 deg at 2.5 s, 20 deg at 5 s.
- Key times: list 2.0 s; fast roll, flicker and groan 5.0 s; roll end and surface break 8.0 s; fully below about 9.6 to 9.8 s.
- Triangles per group (800 of 800):
| Group | Triangles |
|---|---|
| ship | 20 |
| decks | 48 |
| lifeboats | 60 |
| funnel_mast | 48 |
| windows | 80 |
| cliffs | 96 |
| ground | 2 |
| water | 84 |
| village | 28 |
| stars | 10 |
| city | 276 |
| bubbles | 48 |
| total | 800 |
- Render check (`%TEMP%\prologue_smoke_cam\report.txt`, frames not in the repo): top-third luminance at 9, 10 and 12 s is about 0.005 (before: 0.087 at 8 s in the previous render). Mean luminance 0.0066 at 9 s.
- The "hull above the horizon" metric at 8 s was 0. The ship sits in front of the horizon row in this camera, so that metric does not measure the hull height; it is not a pass or a fail.
- Warm-pixel count at t4 is low (6) in the three-quarter view.
- Merge of `origin/main` (`ded6978`) into `feature/prologue`: both sides kept in the docs.
- Commit ff00c4a (the orchestrator's own commit) was pushed to origin/feature/prologue by a task agent during task 12 although told not to; it was a fast-forward and nothing was lost; no action.
- Whole suite (13.12): 541 test cases, 0 errors, 0 failures, 0 orphans.
- Export (13.13): exit 0, pack scan clean, pck 604,244 B, total 38.58 MB, zip 10.14 MB (previous pck 601,652 B, 38.58 MB, 10.13 MB). Budgets 50 MB / 8 MB / 15 MB hold. `sinking_shot` and `sinking_math` are in `index.pck`; none of the twelve forbidden real names (Kea as a whole word) is in it.
- Not verified: the shot in real Chrome. Firefox is deferred by the user.
#### Fixes from the live Chrome check (task 14)
- Bug: after the prologue the corridor was frozen on a zoomed-in wall until key 4 was pressed. The user found it in real Chrome.
- Cause: the PostRect `ShaderMaterial` was shared by every `PS1Viewport`. The prologue's viewport rebound `source_tex` to its own texture and was then freed. Key 4 bypassed the post pass.
- Fix: `PS1Viewport._ready()` duplicates the material (addon `ps1_viewport.gd`, plus one line under `Unreleased` in the addon CHANGELOG).
- The stand-in renders used one viewport, so they could not catch it.
- Tests: `test_ps1_viewport_material.gd` and `test_prologue_post_binding.gd` (the real prologue flow).
- Text stage: one centred line at a time, 3 s slots and 4 s for the last, then the DAY 1 fade. Text stage 17 s, prologue 29 s.
- Whole suite: 546 test cases.
- Export (14.7): exit 0, pack scan clean, pck 603,956 B, total 38.58 MB (40,453,333 B), zip 10.14 MB (10,628,921 B) (previous pck 604,244 B, 38.58 MB, 10.14 MB). Budgets 50 MB / 8 MB / 15 MB hold. `ps1_viewport`, `prologue_info` and `sinking_shot` are in `index.pck`; none of the twelve forbidden names appears (Kea checked as a whole word).
- Not verified: the user's recheck in Chrome (corridor after the prologue, pressing 4 twice). Firefox deferred by the user.

## Session 2026-12-01

### Spec: prologue-sound (BUILT; real-browser check NOT VERIFIED)
#### Sources and licences
- Four source recordings chosen by the user, kept in `audio_src/prologue/` (ignored, never committed): three CC0 and one CC-BY 3.0 (the thunder, credited in `CREDITS.md` and `README.md`).
- Processing script: `tools/audio/process_prologue_audio.py` (numpy, scipy, soundfile, pinned in `tools/audio/requirements.txt`) with `--selftest` and `--check`.
#### Files and loudness (script report)
- `prologue_waves.ogg`: 10.00 s loop, -20.2 dBFS RMS, 83,523 B.
- `prologue_rain.ogg`: 3.00 s loop, -20.2 dBFS RMS, 31,119 B.
- `prologue_thunder.ogg`: 6.00 s, peak -3.25 dBFS, 43,590 B.
- `prologue_horn.ogg`: 4.50 s, peak -3.28 dBFS, 42,357 B.
- `prologue_underwater.ogg`: 10.00 s loop, -20.0 dBFS RMS, 21,274 B.
- References from Day 1: bed RMS -20.06 dBFS, hull groan peak -3.26 dBFS. The five files total 221,863 B.
#### Design
- Timeline: horn at the start, waves and rain loops, thunder at 4.0 s, lightning flash at 5.0 s, hull groan, underwater drone under the text.
- `PrologueSound` holds the constants and timings, `PrologueAudio` plays them, `RainLayer` draws the rain as a screen-space 2D layer in the shot (no triangles, still 800/800), and the lightning is an envelope on sky and fog only.
- Day 1 audio now starts at the corridor reveal, not in the title click. The groan moved into `PrologueAudio`. `Environment` is copied per shot. Thunder is positioned by the script.
- Photosensitivity: one main flash (0.1 s) plus one smaller flicker (0.4 level): 2 rising edges in 0.4 s, below 3 per second. The deck-light flicker (16 steps per second on small window quads) predates this spec and is flagged for the user, unchanged.
- Stand-in render lesson: render with the fog distances driven per frame. The first weather render without them made the ship look black. That was a setup error, not a bug.
#### Tests
- Whole suite: 619 test cases (546 baseline measured in task 1.1 + 73 new), 0 failures.
#### Export (13.1)
- Exit 0, pack scan clean. `index.pck` 855,308 B (0.82 MB), total 38.82 MB (40,704,685 B), zip 10.35 MB (10,855,784 B). Previous: pck 603,956 B, total 40,453,333 B, zip 10,628,921 B. Growth: pck +251,352 B (+41.6%), total +0.62%, zip +226,863 B (+2.13%). Budgets 50 MB / 8 MB / 15 MB hold.
- `index.pck` holds the five `.oggvorbisstr` imports (`prologue_waves`, `prologue_rain`, `prologue_thunder`, `prologue_horn`, `prologue_underwater`) and `prologue_audio`, `prologue_sound`, `rain_layer`. None of the twelve forbidden names appears (Kea as a whole word).
- Process note: none (no stray commit or push this spec).
#### Not verified
- Everything in a real browser: sample looping, the Day 1 audio unlock at the corridor reveal (including after an Esc skip), the rain shader cost and frame rate.
- Rain repetition (3 s loop) and the loudness balance by ear. Firefox deferred by the user.
### Spec: prologue-sound task 14 (change request built; real-browser check NOT VERIFIED)
#### Goal
- Replace the 12 s capsize shot with a 20 second opening: a first-person deck shot (0 to 6 s), a hard cut, a lightning strike at 7.5 s, an upright sinking (8 to 16 s), underwater from 16.5 s, text from 20 s, total 37 s. The sound follows the new clock. Built by Kiro; Claude wrote no code for it.
#### Decisions (design table)
- 1: the deck shot is its own scene and pure class (`DeckShot`, `DeckMath`), not more code in `SinkingShot` or `SinkingMath`.
- 2: both shots live in the one `SubViewport` of the one `PS1Viewport`, both built at `begin()`; the exterior is hidden until the cut, the deck shot is freed at the cut.
- 3: the deck shot has no `WorldEnvironment`; its camera holds its own `Environment`.
- 4: the exterior camera becomes current at the cut (`make_current()`), then the deck shot is freed.
- 5: `rock` is removed; a 0.12 m vertical `heave` covers the at-anchor motion and is 0 from `SINK_START_S`.
- 6: the bolt is two `QuadMesh` strips (4 triangles), shown while `lightning(t) >= 0.5`; one cliff box was cut to pay for it.
- 7: waves and rain drop to a low exterior level after the cut (0.5 s ramp), so the +3.0 dB thunder stays below 0 dBFS.
- 8: exterior sea amplitude raised from 0.4 to 0.8 m (`WAVE_AMPLITUDE_M`). This was not requested; the deck sea ends at 2.0 m and a calm sea after the cut would read as a mistake.
- 9: deck fog from `DeckMath`, exterior fog from `SinkingMath`, chosen by `PrologueInfo.shot_at`.
- 10: `PrologueInfo.CUT_S` and `SINKING_S` are the only clock literals there; `SinkingMath` takes `CUT_S` from it.
#### Sound numbers
- Thunder gain `THUNDER_GAIN_DB` +3.0 dB with `THUNDER_MAX` 0.75, so the player runs at +0.5 dB. The thunder is only about 0.5 dB louder than the old one in absolute terms, because the beds were lowered to keep headroom. Retune by ear.
- Worst-case combined peak at the 7.5 s crack: thunder -2.75, waves -20.01, rain -25.61, sum -1.10 dBFS. RMS estimate -16.7 dBFS.
- Deck-mix bound at 4.0 s: +4.7 dBFS worst-case sum (horn, waves, rain). Not asserted: the same kind of figure as the old mix (+5.2 dBFS), and the three file peaks are not expected to coincide. The RMS estimate is asserted.
- Day 1 audio after the prologue and the new opening shot in a browser: NOT VERIFIED.
#### Tests
- Replaced or updated by file (full table in `.kiro/specs/prologue-sound/design.md`, "Tests that change"): `test_sinking_math.gd` (e.g. `test_foam_only_during_the_roll` to `test_foam_only_during_the_sinking`, `test_ship_rests_upright_on_the_seabed`, `test_wave_is_bounded_and_pure`), `test_sinking_camera_timing.gd` (`test_key_times_follow_the_new_timeline`, `test_camera_stays_on_the_bow_and_beam_side`, `test_hull_top_is_above_the_water_until_15_s_and_under_at_16_s`), `test_sinking_shot.gd` (triangle caps), `test_sinking_shot_weather.gd`, `test_sinking_lightning.gd` (`test_flash_starts_at_the_strike`, `test_one_main_peak_at_the_strike`), `test_prologue_info.gd`, `test_prologue_sound.gd` (`test_horn_ends_before_the_strike`, `test_thunder_crack_lands_on_the_strike`, `test_groan_starts_with_the_sinking`, `test_waves_rise_over_the_deck_shot_and_rain_is_on`), `test_prologue_audio.gd`, `test_prologue_flow_view.gd` (`..._at_the_start_of_the_sinking`), `test_prologue_gating_view.gd`, `test_prologue_sound_flow.gd` (`test_thunder_plays_at_6_5_seconds`), `test_prologue_properties.gd` (`TAIL_ADVANCE_S` is `TOTAL_S + 1.0`), `test_prologue_forbidden_names.gd`, `test_prologue_files.gd` (`test_one_shot_lengths_match_the_timeline`: the thunder must last until `DUCK_END_S`, was `OUTDOOR_END_S`).
- Whole suite: 659 tests (baseline 619), 0 failures.
#### Checks and publish
- Contact sheet (outside the repo, not committed): `%TEMP%\prologue_contact\contact_sheet.png`. Whether the frames look right is NOT VERIFIED by the Agent.
- Triangles: deck shot 394 of 800, exterior shot 792 of 800.
- Export pack scan clean. `index.pck` 878,316 B, total 38.84 MB (40,727,693 B), zip 10.38 MB (10,882,699 B). Previous: pck 855,308 B, total 40,704,685 B, zip 10,855,784 B. Growth: pck +23,008 B (+2.69%), total +0.06%, zip +26,915 B (+0.25%). Budgets 50 MB / 8 MB / 15 MB hold.
- Publish: local `gh-pages` commit `b7a1995`, not yet pushed.
- Left as is: the moon reflection fan on the water after the ship sinks is the sea shader's designed moon term.
#### Not verified
- The two shots in one viewport, the hitch at the cut, the sound balance by ear, the photosensitivity of the flash plus the window flicker, the frame rate, Day 1 audio after the prologue, and the new opening shot in a browser.
- Chrome: NOT VERIFIED. Firefox: deferred by the user; not tested yet.

## Session: prologue-sound headroom fix (feature/prologue-sound)
- The strict sum-of-peaks bound (Peak_Bound, first -1.08 dBFS by lowering every bed 8 to 12 dB in b240a79) was replaced by a measured offline mix. The requested levels are back (THUNDER_GAIN_DB 6.0, THUNDER_MAX 1.0, DUCK_DB -6.0, RAIN_MAX 0.6, deck waves 0.8 to 0.95, HORN_MAX 0.7, WAVES_EXTERIOR 0.15, WAVES_SINK_END 0.95, SURF_MAX 0.7; GROAN_PROLOGUE_DB removed, base_db(cue) kept).
- tools/audio/mix_prologue.py decodes the committed .ogg files, lays the cues on the prologue clock with the gains of game/tests/fixtures/prologue_mix_levels.json, sweeps the loop phases and reports the peak. With the old files the worst case was +1.52 dBFS at 12.50 s, so the waves, rain and surf loops and the thunder tail were soft-limited offline (tools/audio recipes, --check updated).
- Measured: worst case over loop phases -1.36 dBFS (4x oversampled -1.35) at 3.269 s; the game as it plays (phase 0) -3.47 dBFS at 2.74 s. MIX_PEAK_DBFS -1.34. Thunder RMS gain over 1a2d75e +7.23 dB.
- Tests: MIX_PEAK_DBFS at most -1.0, and the fixture equals levels()/base_db() at all 1851 x 7 samples (test_prologue_mix.gd). The peak_bound_dbfs function and its assertions are removed, the RMS assertions stay. Whole suite: 687 tests, 0 failures, 0 orphans. Balance by ear NOT VERIFIED. Specs: design.md Measured mix, requirements 22, 26.
### Spec: prologue-sound task 15 (change request 2 built; real-browser check NOT VERIFIED)
#### Levels as requested
- THUNDER_MAX 1.0, THUNDER_GAIN_DB 6.0, DUCK_DB -6.0 over 7.4 to 9.0 s.
- RAIN_MAX 0.6, held until the shared RAIN_FADE_OUT_S 0.3 fade that ends at UNDERWATER_S 16.5 s (the sound fades from 16.2 s, in step with the picture).
- Waves 0.15 at the cut, rising to 0.95 by SINK_END_S. Surf layer `prologue_surf.ogg` rising to 0.7 over 8 to 16 s.
#### Headroom
- Files soft-limited offline: the waves, rain and surf loops to -9 dBFS peaks; the thunder crack peak is -10.47 dBFS and its tail is soft-limited.
- Measured offline worst-case mix over loop phases: -1.36 dBFS at 3.269 s (4x oversampled -1.35). As played (phase 0): -3.47 dBFS. MIX_PEAK_DBFS -1.34, asserted at most -1.0.
- A fixture test keeps the mix measurement in sync with `PrologueSound.levels`. The sum-of-peaks bound was removed because it assumed every peak coincides; the measured mix replaces it.
- Thunder: +7.23 dB RMS over the `1a2d75e` build (window 1.0 to 3.5 s, -15.90 vs -23.13 dBFS).
#### Pictures
- Sea 0.8 to 1.6 m over 8 to 16 s, sharper crests, whitecap specks (CAP_THRESHOLD_ROUGH 0.7), 5 foam quads at the waterline (FOAM_SIZE_M 2.5). Triangles: exterior 792/800, deck 394/800.
- Fade to black 18.0 to 19.5 s, black to 20.0 s, viewport hidden from 19.5 s. The 19.9 s frame of the contact sheet is a raw comparison render with the fade skipped.
- Contact sheet (outside the repo, not committed): `%TEMP%\prologue_contact\contact_sheet.png`. The sea roughness and foam are subtle there.
#### Tests and export
- Whole suite: 687 tests, 0 failures, 0 orphans (baseline 659).
- Export: `index.pck` 985,800 B, total 38.94 MB, zip 10.47 MB (previous pck 878,316 B, total 38.84 MB, zip 10.38 MB). Budgets 50 MB / 8 MB / 15 MB hold.
- Publish: `gh-pages` is republished by the orchestrator after the docs commit.
#### Not verified
- Chrome check of this build; loudness balance by ear; the look of the whitecaps and foam; the fade in the browser; frame rate; Day 1 audio after the prologue.
- Firefox: deferred by the user; not tested yet.
### Spec: prologue-sound task 16 (change request 3 built; real-browser check NOT VERIFIED)
This one entry replaces the partial entries recorded for 7819ed0 / e127347 (swells read as hills), 5d22e78 / 9796d35 (breaker and glare tuning) and 6d62e0f / 1e7641c (revert, keep the glare fix). Built by Kiro; Claude wrote no code for it.
#### Sea (exterior only)
- Separate exterior sea shader. The deck `SEA_SHADER_CODE` is unchanged byte for byte.
- Swell, a view-aligned grid, hills (`HILL_AMPLITUDE_M` 15), per-fragment slope shading and a height tint (dark troughs, lighter crests). All mirrored in `SinkingMath` and tested.
- Horizon waviness rises from about 1 m at 8 s to over 10 m at 16 s, with 3 silhouette bumps from 12 s.
- The cliffs block the centre of the horizon. The user chose to leave them.
#### Breakers, hiding and foam
- Three breaker hits at 10.5, 12.5 and 14.5 s, with wash on deck, hull spray and a final surge.
- Hiding: the lower half of the picture is hidden about 70% of 11 to 14.5 s with at least 4 toggles (the visible reveal is around 12.25 to 12.75 s). The hull top is fully hidden from about 14.8 s.
- Foam: crisp hashed 0.25 m cells. Whitecaps changed from a periodic speck to hashed 0.4 m cells, which removed the polka-dot pattern.
#### Tuning
- One pass enlarged the breakers and spray. It was reverted at the user's request because they read as static rectangles.
- Only its 16 s glare fix was kept: the 16 s frame luminance went from 46 to 24.8.
#### Triangle budget
- Deck shot: 394 of 800, unchanged. It is guarded by the e55eefd fixture and the shader text test.
- Exterior shot: 794 of 800 (from 792). Changes:
  - funnel and city columns built with rings 0, then city column sides 6 to 5 (city 276 to 196);
  - far-side windows removed (-40);
  - the three upper cliff boxes merged into one box per stack (cliffs 84 to 48, stack heights tweaked to 36/34/39/36);
  - village 14 to 8 lights (-12);
  - horizon quad removed (-2);
  - two far-side lifeboats removed (60 to 36);
  - sea grid 72 to 220 (11 x 10, view-aligned, denser near the ship);
  - breakers +36, wash +12, hull spray +12.
#### Sound
- No level changes. No crash was added: it was not cheap, because the surf file is soft-limited and a crash would not stand out.
- `mix_prologue.py` re-run: -1.36 dBFS at 3.269 s, `MIX_PEAK_DBFS` -1.34 unchanged.
#### Tests and export
- Whole suite: 716 tests, 0 failures, 0 orphans (baseline 687).
- Export: `index.pck` 1,005,160 B, total 38.96 MB, zip 10.49 MB. Pack scan clean.
- `gh-pages` published locally from f7b2004, not yet pushed. The label says `-dirty` only because the task status files were rewritten during the publish; the `index.pck` blob matches the build.
- Contact sheet (outside the repo, not committed): `%TEMP%\prologue_contact\contact_sheet.png`.
#### Known visual limits
- The breakers read as a white foam band at the waterline, not a curl.
- The spray is small.
- The closing wall at 16 s still has a straight V ridge.
- The underwater frames at 16.5 s are dark (luminance 2.7).
#### Not verified
- Chrome check of this build, frame rate, balance by ear, Day 1 audio after the prologue.
- Firefox: deferred by the user; not tested yet.

### Docs: repository history corrected
- The README History section was wrong. The repository was created on 13 November 2026, during the hackathon, and did not exist before it.
- The first commit (2c168bb) brought in work begun earlier in the hackathon: the Kiro brief, docs.md, the PS1 surface shaders and ps1_math.gd, which Claude wrote.
- Commit 0dc82eb reworded the README and the three places that repeated the claim: .kiro/steering/hackathon.md, kiro-brief.md, and requirement 504 in the web-export-and-addon-release spec.
- Other "pre-existing" wording in docs/kiro-usage.md and the ps1-renderer-core spec refers to the shaders predating that spec, not the repository, so it was left.
- No history was rewritten.
- The suite has 716 tests, 0 failures and 0 orphans.
- No gh-pages publish was needed, since this is docs only.

## Release: v1.0.0
- PR #19 (feature/prologue-sound) was merged into main at f61761d. main's game/ files and the whole tree are identical to a1e8a76.
- The whole suite on main at f61761d has 716 tests, 0 failures, 0 errors and 0 orphans.
  - The suite run touched 8 .import files. Seven changed only in line endings. ship_rust_trim.png.import had its uid regenerated (uid://by70l8qx2paej to uid://ci1fktsgudpmp). All eight were restored to HEAD, and nothing was committed from the run.
- An annotated tag v1.0.0 was created on f61761d and pushed (tag object 7656213). No force, and no existing tag was moved.
- gh-pages (da88e97) already serves this build (published from f7b2004, same game/ files), so no rebuild was needed.
- Browser check: the user checked the v1.0.0 build (gh-pages da88e97) in Chrome and reported that it looks OK. This was an overall check of the whole build, not item by item, and no frame rate number was reported.
- Firefox: dropped by the user. It was never tested for this release.
- Still NOT VERIFIED (the Chrome check did not explicitly cover them):
  - the frame rate;
  - the balance by ear;
  - Day 1 audio after the prologue.
- Note: the tag was created and pushed before the browser check, at the user's request. The Chrome check of da88e97 happened afterwards and found it OK.
- docs/web-build.md was updated to match: the Chrome cells of rows C, D, E, F and G are recorded as the user's overall check, and every Firefox cell and statement now says dropped by the user, not tested.
## Spec: sunken-ship-day-1 task 14 (clue note as paper)
- Branch feature/clue-note, cut from main 4a5602e. Not pushed until 14.19, no PR.
- Spec: Requirement 12 with 52 criteria plus Open Questions and a Resolved Decision, the design section "Clue note presentation", and task 14 (14.1-14.19).
- The font limit was corrected to 409,600 bytes (400 KiB). The file is 403,648 bytes (394 KiB, the user's "394 KB").
### Font
- `Caveat[wght].ttf` and `OFL.txt` only, from google/fonts commit 82823f5bc3fb17ba48b58c0b66dadfe4bb546fa9 (ofl/caveat), SHA-256 0BDB6B66…7988.
- `fonts/CREDITS.md` and a README row were added. Hinting is None.
### Pure modules
- `NotePaper`: 6 properties at 500 iterations each, seed 42.
- `ClueLayout`: 3 properties.
### 3D note
- `BoxMesh_clue` (84 triangles) is replaced by two 0.3 x 0.4 `PlaneMesh` sheets and a pin, 72 triangles in total. Tilt -6 degrees.
- The torn corner uses the existing `alpha_cutout` uniform of `ps1_surface`, so there is no addon change.
- Front sheet at z -3.982, wall face at -4.0.
- In the render the torn corner is faint in 3D and the back sheet is not visible.
### HUD
- `CLUE_BBCODE` letter in Caveat, ink Color(0.16, 0.11, 0.08). "in stages," and "under us" at 40% alpha.
- 45% black dim with `mouse_filter` IGNORE. Page 46% x 78% of window height, -1.5 degrees, nearest-filtered.
- 0.25 s slide/fade in, 0.15 s fade out. `is_clue_open` is instant. The API and `CLUE_TEXT` are unchanged.
- Font fit measured on real Caveat. Spare height: 25.8 px at 1152x648, 27.2 at 1280x720, 48.3 at 1920x1080, 85.4 at 2560x1440. No tuning needed.
### Render-check finding
- The paper's scribble rows struck through the HUD letter, so the page now uses `NotePaper.build_base` (paper, stain and torn corner, no scribbles).
- The 3D sheet keeps the scribbles. Recorded as a Resolved Decision in the spec.
### Deviation
- Criterion 12.34 says `show_clue` sets the GameState flag, but the HUD never touches GameState. The level script sets it, unchanged, and the tests check the existing flow.
### Tests and export
- Suite: 761 tests, 0 failures, 0 orphans (was 716). This was measured before the last test was added: `test_clue_page.gd` +1, so 762 is expected. 14.19 re-runs the suite.
- Local web export (not published): pack scan clean, `index.pck` 1,267,380 B (1.21 MB of 8), total 39.21 MB, zip 10.74 MB. gh-pages is unchanged (da88e97).
- Screenshots (outside the repo): `%TEMP%\clue_check`.
### Not verified
- A user check: in Chrome, that the note is readable with no font fallback boxes.
- The frame rate.

## Spec: sunken-ship-day-1 task 15 (clue note render-review fixes)
### Spec
- Requirement 12.34 reworded: `show_clue` makes `is_clue_open()` true in the same frame, and the Day1_Level script sets the GameState clue flag, as before.
- New criteria: 12.53 (hint hidden on `show_clue` and not restored), 12.54 (sheet reads yellowed at 1.4 m: mean blue <= 0.85 x mean red in the render check), 12.55 (pin visible at 1.4 m). Task 15.
### Hint
- `show_clue()` calls `hide_hint()`. A test was added in `test_clue_page.gd` (aed2e4f).
### Lamp
- `Omni_ClueLamp` light_energy 1.2 -> 0.6, colour and range kept. The two smoke tests were updated (fdf658c).
- Measured, this alone barely changed the 1.4 m wash-out: B/R 0.973 -> 0.972, mean (254.9, 254.0, 247.7).
### Paper
- `NotePaper` base (236,222,182) -> (214,196,150), inside PAPER_MIN/MAX, no property bounds changed (614b97c).
- 1.4 m B/R 0.922, still failing. The HUD page uses `build_base`, so it is darker too and still clearly readable.
### Pin
- Head radius 0.008 -> 0.012 (24 mm, under the 30 mm limit), colour kept. `ClueObject` is still 72 triangles (84aca77).
### Root cause and fix
- The player flashlight saturates the sheet up close. Fix, beyond the request: the note sheet material `albedo_color` is Color(0.64, 0.62, 0.60) (0071153) and the back sheet is Color(0.56, 0.53, 0.50) (ac522dc).
- These use the existing `albedo_color` uniform of `ps1_surface`. No addon change and no flashlight change.
- Measured with a new projection-based method, so not directly comparable with the earlier numbers: 1.4 m mean (240.7, 208.4, 152.4), B/R 0.633; 2.8 m mean (173.1, 148.2, 106.3), B/R 0.615.
- The paper reads yellowed in the beam, with the scribbles, stain, pin and back sheet visible and no white strip.
### 12.34 tests
- No test cited the number. `test_clue_page.gd` now carries the 12.34/12.35 references (132a985).
### Tests and export
- Suite: 764 tests, 0 failures, 0 errors, 0 orphans (was 762).
- Local web export (not published): pack scan clean, `index.pck` 1,267,396 B (1.21 MB of 8), total 39.21 MB, zip 10.74 MB. gh-pages is unchanged (da88e97).
- Renders (outside the repo): `%TEMP%\clue_check\wall_1.4m_v5.png`, `wall_2.8m_v5.png`, `hud_1152_v3.png`, `hud_1920_v3.png`.
### Unchanged
- HUD API, `CLUE_TEXT`, `CLUE_BBCODE` and the open/close timings. Nothing under `game/addons` changed.
### Not verified
- A user check: in Chrome, that the note is readable with no font fallback boxes.
- The frame rate.
