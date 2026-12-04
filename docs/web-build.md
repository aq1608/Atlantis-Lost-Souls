# Web build: Atlantis: Lost Souls

How to build, publish and check the single-threaded web export of the game.

## Status

| Item | State |
|---|---|
| Web preset (`game/export_presets.cfg`) | Written |
| Headless export, size check, pack scan, zip | Run by the Agent, passed |
| Plain local HTTP check (200s, wasm content type, no COOP/COEP headers) | Run by the Agent, passed |
| Addon zip smoke test, headless and windowed | Run by the Agent (see `docs/progress.md` for the results) |
| First `gh-pages` commit (source `030f268`) | Could not start: the project had no main scene (`run/main_scene` was missing). Replaced. |
| Republished `gh-pages` (source `888d10d`) | Fixed the missing main scene but had no sound (see the next rows). Superseded. |
| Republished `gh-pages` (source `affbd23`, second republish) | Adds `default_bus_layout.tres`, which fixes the silent build. Confirmed in real Chrome. |
| No sound on Web: runtime-created buses form a muted loop. Fixed by `default_bus_layout.tres`. | Fixed in the build. Audio in real Chrome: OK (user hears it). Audio in Firefox: dropped by the user, not tested. |
| GitHub Pages | Enabled by the user. Live at `https://aq1608.github.io/Atlantis-Lost-Souls/`; the live build was checked by Claude and by the user in real Chrome. Firefox: dropped by the user, not tested. |
| Game in Chrome | OK: the full Chrome checklist passed (see the Browser checklist) |
| Game in Firefox | Dropped by the user, not tested |
| Pointer lock, Tab focus, audio start, 3D panning, 60 fps, shader compile in a browser | Chrome: OK. Firefox: dropped by the user, not tested |
| Audio in real Chrome | OK (user hears it; Claude measured output peak 0.52) |
| Audio in real Firefox | Dropped by the user, not tested |
| Republished `gh-pages` (source `e901d9b`, includes the controls card) | `index.pck` 561,484 bytes, `build/web/` total 38.54 MB, zip 10.10 MB. Card, first-click capture and console are NOT VERIFIED in a browser (checks C and D). |
| Republished `gh-pages` (source `35342dc`, includes the prologue) | `index.pck` 591,092 bytes, `build/web/` total 38.57 MB, zip 10.12 MB. Pushed by task 11.1. Prologue, audio start and frame rate are NOT VERIFIED in a browser. |
| Republished `gh-pages` (republished after the capsize rework (task 12.8)) | `index.pck` 601,652 bytes, `build/web/` total 38.58 MB, zip 10.13 MB (previous: pck 591,092 bytes, total 38.57 MB, zip 10.12 MB). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Prologue, audio start and frame rate are NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |
| Republished `gh-pages` (republish after the camera and timing pass (task 13)) | `index.pck` 604,244 bytes, `build/web/` total 38.58 MB, zip 10.14 MB (previous: pck 601,652 bytes, total 38.58 MB, zip 10.13 MB). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Pushed by task 13.15. Prologue, audio start and frame rate are NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |
| Republished `gh-pages` (republished after the Chrome-check fixes (task 14)) | `index.pck` 603,956 bytes, `build/web/` total 38.58 MB (40,453,333 bytes), zip 10.14 MB (10,628,921 bytes) (previous: pck 604,244 bytes, total 38.58 MB, zip 10.14 MB). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Pushed by task 14.8. NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |
| Republished `gh-pages` (republish after the prologue sound (spec prologue-sound)) | `index.pck` 855,308 bytes (0.82 MB), `build/web/` total 38.82 MB (40,704,685 bytes), zip 10.35 MB (10,855,784 bytes) (previous: pck 603,956 bytes, total 40,453,333 bytes, zip 10,628,921 bytes; growth pck +251,352 bytes (+41.6%), total +251,352 bytes (+0.62%), zip +226,863 bytes (+2.13%)). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Pushed by task 13.3. Prologue sound, rain and lightning, and the later Day 1 audio start are NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |
| Republished `gh-pages` (republish after the 20 second opening shot (spec prologue-sound task 14)) | `index.pck` 878,316 bytes, `build/web/` total 38.84 MB (40,727,693 bytes), zip 10.38 MB (10,882,699 bytes) (previous: pck 855,308 bytes, total 40,704,685 bytes, zip 10,855,784 bytes; growth pck +23,008 bytes (+2.69%), total +23,008 bytes (+0.06%), zip +26,915 bytes (+0.25%)). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Local `gh-pages` commit `b7a1995`, not yet pushed. NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |
| Republished `gh-pages` (republish after change request 2 (spec prologue-sound task 15)) | `index.pck` 985,800 bytes, `build/web/` total 38.94 MB, zip 10.47 MB (previous: pck 878,316 bytes, total 38.84 MB, zip 10.38 MB; growth pck +107,484 bytes (+12.24%), total +0.10 MB, zip +0.09 MB). Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. The orchestrator republishes `gh-pages` after the docs commit. Louder thunder, surf layer, rain to the end, rougher sea with foam, fade to black: NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). Balance by ear and Day 1 audio after the prologue are NOT VERIFIED. |
| Republished `gh-pages` (republish after change request 3 (spec prologue-sound task 16)) | `index.pck` 1,005,160 bytes, `build/web/` total 38.96 MB, zip 10.49 MB (previous: pck 985,800 bytes, total 38.94 MB, zip 10.47 MB). Pack scan clean. Budgets 50 MB / 8 MB / 15 MB (zip provisional) hold. Published locally from `f7b2004`, not yet pushed. The build label says `-dirty` only because the task status files were rewritten during the publish; the `index.pck` blob matches the build. The swells, breakers, foam, frame rate and Day 1 audio after the prologue are NOT VERIFIED in Chrome or Firefox (Firefox dropped by the user, not tested). |

Note on the republish rows above: a row that says NOT VERIFIED in Chrome records the state when that build was published. The user's overall check of the `da88e97` build (v1.0.0), reported as looks OK in Chrome, covers the current build. It did not explicitly cover the frame rate number, the balance by ear or Day 1 audio after the prologue, which stay NOT VERIFIED. Firefox rows say dropped by the user, not tested.

The Agent cannot run a real Chrome or Firefox. Claude made one partial check in a Chromium-based in-app browser (see the second table in the Browser checklist). The Chrome column of the Browser checklist is now recorded from real Chrome. Firefox was dropped by the user and was not tested for this release. The user checked the v1.0.0 build (gh-pages da88e97) in Chrome and reported it looks OK; that is an overall check of the whole build, not item by item.

A `--headless` run uses a dummy renderer. A headless export or test run cannot compile shaders, so it
proves nothing about them. Only a browser run (or the windowed addon smoke pass) does.

## Known issue: no sound on Web (fixed; confirmed in real Chrome, Firefox not tested)
- Symptom: the published page (source `888d10d`) was silent.
- Cause: `AudioManager._ensure_buses()` created the Ambience and SFX buses at runtime. In the Web export Godot wired Master back into them, so the Web Audio graph formed a loop and Chromium muted the output.
- Found by Claude on the live `gh-pages` build.
- Fix: `game/default_bus_layout.tres` defines Ambience and SFX (both send to Master) so they exist at startup.
- Claude's scratch check (Chromium-based, scratch Web export, not a real-browser check): no loop, output peak about 0.5 instead of 0.0, ambience and stalker steps play, ambience still playing at 94 s.
- Real Chrome: the user hears the ambience and Claude measured an output peak of 0.52 (checks 3, 10 and 16, Chrome column: OK). Audio in Firefox: dropped by the user, not tested.
- Rule for later work: define every audio bus in the layout. Do not create buses at runtime.
## Known issue: corridor frozen after the prologue (fixed)
- Symptom: after the prologue the corridor stayed frozen on a zoomed-in wall. Pressing key 4 (post pass) brought it back.
- Cause: the PostRect `ShaderMaterial` was shared by every `PS1Viewport`. The prologue's viewport rebound `source_tex` to its own texture on that shared material, and was then freed, so the game's viewport kept pointing at a dead texture. Key 4 bypassed the post pass, which hid the problem.
- Found by the user in real Chrome.
- Fix: `PS1Viewport._ready()` duplicates the material, so each instance binds its own `source_tex`.
- Tests: `test_ps1_viewport_material.gd` and `test_prologue_post_binding.gd` (the second runs the real prologue flow).
- Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Checklist row F is covered by that overall check. Firefox: dropped by the user, not tested.
## Controls card and startup pointer lock

- A controls card now shows on the first start of a session.
- The mouse is no longer captured when the scene starts. The first click on the card closes it and captures the mouse.
- The pointer-lock error that appeared in the console before the first click should now be gone, because the startup capture attempt was removed.
- Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Checklist rows C and D are covered by that overall check.
- Firefox: dropped by the user, not tested.

## Prologue

- The game opens with a prologue: title, sinking shot, text lines, then the controls card.
- The sinking shot is 480 triangles on the PS1 shaders, drawn in a second viewport. This adds a second WebGL viewport, so watch the frame rate during the sinking shot. It is the heaviest 3D moment of the intro and its frame rate is NOT VERIFIED.
- History (replaced by the 20 second opening, see "Opening shot rework"): The sinking shot is now 12 s (was 8 s). The ship capsizes onto its side while sinking, and the lights go out at the fast roll.
- The shot shows a sea surface, a moon strip and a horizon, and world-space bubbles. The drowned city is revealed in the last 3 s.
- The shot is now 790 of 800 triangles (was 480). Its frame rate in a browser is still NOT VERIFIED in Chrome (the user's overall check did not cover it). Firefox: dropped by the user, not tested.
- A click or Esc skips the prologue.
- History (replaced by the upright sinking): Camera and timing pass (task 13): the shot is a three-quarter view off the bow on the side the ship rolls toward, so the superstructure tips toward the camera. The list starts at 2 s, the hull stays partly above the water until 8 s, and the final drop takes about 1.7 s. There is no moon band on the underside of the sea from 9 s. The sky has 5 stars and the cliffs stand at three distances. The shot is 800 of 800 triangles. Its frame rate in a browser is still NOT VERIFIED in Chrome (the user's overall check did not cover it). Firefox: dropped by the user, not tested.
- It plays once per session.
- Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Firefox: dropped by the user, not tested.

- Text stage (task 14): one centred line at a time. Each line has a 3 s slot and the last line has 4 s, then the DAY 1 fade. The text stage is 17 s and the whole prologue is 29 s.
- Fix for the frozen corridor after the prologue: see "Known issue: corridor frozen after the prologue" above. Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Firefox: dropped by the user, not tested.
- Sound (spec prologue-sound): waves and rain loops, a horn at the start, thunder at 4.0 s with the lightning flash at 5.0 s, the hull groan, and an underwater drone under the text. Day 1 audio (`AudioManager.start()`) now starts at the corridor reveal, not in the title click. The user checked the da88e97 build in Chrome: looks OK (overall check of the whole build). Day 1 audio after the prologue and the balance by ear are not explicitly covered, so they stay NOT VERIFIED.
- Rain: a screen-space 2D layer in the shot, no triangles. The shot is still 800 of 800 triangles. Its cost and frame rate are NOT VERIFIED.
- Photosensitivity: one main flash (0.1 s) plus one smaller flicker (0.4 level) gives 2 rising edges in 0.4 s, below 3 per second. No formal analysis. The deck-light flicker predates this spec and runs 16 steps per second on small window quads; it is flagged for the user and unchanged.
- Opening shot rework (spec prologue-sound, task 14). The 12 s capsize shot is replaced by two shots in the one viewport. Timeline: deck shot 0 to 6 s, hard cut at 6.0 s, lightning strike at 7.5 s, upright sinking 8 to 16 s, underwater from 16.5 s, text from 20 s, total 37 s. The lines above that describe the 12 s capsize are kept as history.
- Triangles: deck shot 394 of 800, exterior shot 792 of 800. Rain is a screen-space layer and adds none.
- Sound changes: louder waves over the deck shot, thunder crack at the strike (7.5 s) with `THUNDER_GAIN_DB` +3.0 dB, a 3 dB duck of waves and rain around the strike, and the hull groan at 8.0 s. Worst-case combined peak at the crack is -1.10 dBFS, RMS estimate -16.7 dBFS. The thunder is only about 0.5 dB louder than before in absolute terms, because the beds were lowered to keep headroom. The balance is to be retuned by ear.
- Also changed, not requested: the exterior sea amplitude went from 0.4 to 0.8 m. The moon reflection fan on the water after the ship sinks is the sea shader's designed moon term and was left as is.
- Tests: whole suite 659 tests (baseline 619), 0 failures.
- Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Not covered by that check, so still NOT VERIFIED: the frame rate, the sound balance and Day 1 audio after the prologue. The user did not report on the other items (both shots in one viewport, the hitch at the cut, the photosensitivity of the flash plus the window flicker). Firefox dropped by the user, not tested.
- Change request 3 (spec prologue-sound, task 16): the exterior sea has its own shader (the deck `SEA_SHADER_CODE` is untouched, byte for byte) with swell, a view-aligned grid, hills (`HILL_AMPLITUDE_M` 15), per-fragment slope shading and a height tint. Three breakers hit at 10.5, 12.5 and 14.5 s with wash on deck, hull spray and a final surge. The lower half of the picture is hidden about 70% of 11 to 14.5 s with at least 4 toggles, and the hull top is fully hidden from about 14.8 s.
- Triangles: exterior shot 794 of 800 (was 792), deck shot 394 of 800 (unchanged). Whole suite 716 tests, 0 failures, 0 orphans (baseline 687). Sound unchanged: no level change and no crash added; `mix_prologue.py` re-run gives -1.36 dBFS at 3.269 s, `MIX_PEAK_DBFS` -1.34.
- Known visual limits: the breakers read as a white foam band at the waterline, not a curl; the spray is small; the closing wall at 16 s has a straight V ridge; the cliffs block the centre of the horizon (the user chose to leave them); the underwater frames at 16.5 s are dark (luminance 2.7).
- Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build). Still NOT VERIFIED: the frame rate, the balance by ear, Day 1 audio after the prologue. Firefox dropped by the user, not tested.
## Prerequisites

- Godot 4.7.2 stable (`--version` must start with `4.7.2.stable`).
- Godot 4.7.2 web export templates installed. The Web preset needs
  `%APPDATA%\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip`. All 8 web zips are installed
  on the working machine.
- Windows PowerShell 5.1 or PowerShell 7, git, and Python (only for the local server).
- The Godot path in `-Godot <path>` or the `GODOT_PATH` environment variable.

### If the templates are missing

`tools/export_web.ps1` stops with exit code 2 and prints the steps. They are:

1. In the Godot 4.7.2 editor: `Editor > Manage Export Templates > Download and Install`, or
   `Install From File` with `Godot_v4.7.2-stable_export_templates.tpz` from the official Godot 4.7.2
   release page.
2. Compare the downloaded `.tpz` with the checksum listed for it in `SHA512-SUMS.txt` on the same release
   page. No checksum value is written in this repository.
3. Check the expected file exists, then run the script again.

The Agent does not download or install templates, addons or MCP servers.

## Build

```powershell
$env:GODOT_PATH = "<path to Godot 4.7.2 console executable>"
tools/export_web.ps1            # add -SkipZip to skip the itch.io zip
```

The script imports the project, exports the `Web` preset to `build/web/index.html`, checks the four
required files, scans `index.pck` for test and addon-demo paths, prints the size table, writes `.nojekyll`
and builds `build/atlantis-lost-souls-web.zip`. `build/` is ignored by git.

`export_web.ps1` also checks that `run/main_scene` is set in `project.godot` and that the file it names exists. If not, it exits with code 8 before it exports.

Files written to `build/web/` by the export:

`.nojekyll`, `index.html`, `index.js`, `index.wasm`, `index.pck`, `index.png`, `index.icon.png`,
`index.apple-touch-icon.png`, `index.audio.worklet.js`, `index.audio.position.worklet.js`.

### Measured sizes (export after the bus-layout fix)

| Item | Size |
|---|---|
| `index.wasm` | 39,514,754 bytes |
| `index.pck` | 553,444 bytes (552,396 after the main-scene fix, 552,220 in the first export) |
| `build/web/` total | 38.53 MB |
| `atlantis-lost-souls-web.zip` | 10.11 MB |

Budgets: total 50 MB, `index.pck` 8 MB, zip about 15 MB (provisional, derived from the wasm and now
measured at 10.11 MB). The engine wasm is almost all of the size. The game assets are about 0.5 MB.
The Agent's export matches the earlier test export on the working machine (wasm about 39.5 MB, pck about
0.6 MB).

## Local test

```powershell
python -m http.server 8080 --directory build/web
```

Open `http://localhost:8080/`. This server sends no special headers, which is what the single-threaded
build needs. The Agent's HTTP check confirmed the four main files answer 200 and that `index.wasm` has
content type `application/wasm`. That check did not run the game.

## Publish to GitHub Pages (primary host)

The web build never goes on `main`. It goes on a separate orphan `gh-pages` branch that holds only the
exported files.

1. Preview: `tools/publish_web.ps1 -DryRun`. It lists the files and the planned commit message and changes
   nothing. It exits 10 if the source folder has a stray file, a sub-folder or a missing required file.
2. Commit locally: `tools/publish_web.ps1`. It works in a temporary git worktree, so your checkout and
   branch stay as they are. A second run with no change reports "up to date".
3. **User action:** push the branch (task 11.6 pushes `gh-pages` once, with the user's authorisation; later pushes are yours), either `tools/publish_web.ps1 -Push` or `git push origin gh-pages`.
   The script never force-pushes. Publish on purpose, not on every change: each new `index.wasm` adds about
   40 MB (uncompressed) to the branch history.
4. **User action:** on GitHub, open `Settings > Pages`, set the source to `Deploy from a branch`, the branch
   to `gh-pages` and the folder to `/ (root)`. Save.
5. **User action:** open the Pages address once it is built, run the browser checklist below, then put the
   address in the root `README.md` in place of `PLAY_LINK_PLACEHOLDER`.

Do not use `docs/` as the Pages source. It holds the project notes.

## itch.io (optional, only if time allows)

Do this only after the Pages build works. All steps are User actions.

- Upload `build/atlantis-lost-souls-web.zip` (made by `tools/export_web.ps1`) as an HTML project. The zip
  has `index.html` at its root.
- Set the viewport to 1152 x 648 and enable the fullscreen button.
- Leave the SharedArrayBuffer option off. The build is single-threaded and does not need it.
- Risk: itch.io shows the game in an iframe, and an iframe can refuse pointer lock unless it is allowed to
  use it. If mouse look fails there, try fullscreen first. The Pages link has no iframe, so it is the
  link to submit.

## Canvas and window facts

- `game/project.godot` has no `display/window` section. The window is the Godot default of 1152 x 648 and
  stretch mode is disabled.
- The HUD uses edge and centre anchors. The quirk panel is about 680 x 284 px and needs a canvas of at
  least 700 x 300 CSS pixels to be fully visible.
- Text does not scale with the canvas, because stretch is disabled.
- `PS1Viewport` keeps the 4:3 image centred with letterbox bars when the canvas is resized.
- The Web preset uses canvas resize policy 2 (adaptive) and focuses the canvas on start.

## Shader review (WebGL2 / Compatibility)

Reviewed by reading `ps1_surface.gdshaderinc`, `ps1_surface.gdshader`, `ps1_surface_pixel_lit.gdshader`,
`ps1_post.gdshader` and `game/lost_souls/level/ps1_ship_surface.gdshader`. No feature appeared that is not
in this table. Headless runs cannot compile shaders, so every row stays `Reviewed by reading` until the
browser console is checked.

| Feature | File | Why it needs a look in WebGL2 | Status |
|---|---|---|---|
| `global uniform` bool, vec2, vec4 (color), float | all PS1 shaders | The 12 globals must exist in the project with matching types | Reviewed by reading |
| Clip-space snap `floor(clip.xy / clip.w * half_res + 0.5)` | surface, ship surface | Needs precision in the vertex stage | Reviewed by reading |
| `varying flat int face` | ship surface | Integer varyings need `flat`, which GLSL ES 3.00 allows | Reviewed by reading |
| `const int BAYER[16]` indexed at run time | post | GLSL ES 3.00 allows run-time indexing of constant arrays | Reviewed by reading |
| `filter_nearest`, `repeat_enable` samplers | all | Hints are supported in Compatibility; no mipmaps needed | Reviewed by reading |
| `ViewportTexture` bound in code | `PS1Viewport` | Set with `set_shader_parameter` at `_ready` | Reviewed by reading |
| No `hint_screen_texture` | all | Not used, so the screen-copy cost does not apply | Reviewed by reading |
| `vertex_lighting` | surface, ship surface | Compatibility draws at most 8 lights per mesh | Reviewed by reading |
| `discard` under `alpha_cutout` | surface | Early-out is lost on some GPUs; the game leaves it off | Reviewed by reading |

If the browser console shows a shader error, copy the exact message into `docs/progress.md` and stop for a
decision.

## Browser checklist (User)

Run in Chrome and in Firefox on a mid-range laptop. Serve `build/web` locally first, or use the Pages
address once it is live. Record results in your own words; the Agent copies them into
`docs/progress.md` as you report them.

| # | Check | Chrome | Firefox |
|---|---|---|---|
| A | Page starts: the first corridor appears and no "Can't run project: no main scene defined" screen is shown | OK (Claude + user; confirmed by the user in real Chrome) | Dropped by the user, not tested |
| B | First click captures the mouse (pointer lock); the console may show one pointer-lock error before the first click, which is the startup capture attempt | OK (user, real Chrome) | Dropped by the user, not tested |
| 1 | Page loads and the loading bar completes | OK (user, full run) | Dropped by the user, not tested |
| 2 | `crossOriginIsolated` is `false` in the console and there is no `SharedArrayBuffer` error | OK (Claude, real Chrome; confirmed by the user in real Chrome) | Dropped by the user, not tested |
| 3 | Click to start: mouse is captured, ambience starts | OK (user hears it; Claude measured output peak 0.52) | Dropped by the user, not tested |
| 4 | Mouse look works | OK (user, full run) | Dropped by the user, not tested |
| 5 | Walk the corridors (WASD) | OK (user, full run) | Dropped by the user, not tested |
| 6 | Flashlight toggles with F | OK (user, full run) | Dropped by the user, not tested |
| 7 | The stalker appears and vanishes in the beam | OK (user, full run) | Dropped by the user, not tested |
| 8 | Tab opens the quirk panel with live state, focus stays on the canvas | OK (Claude; confirmed by the user in real Chrome) | Dropped by the user, not tested |
| 9 | Keys 1 to 6 toggle each quirk | OK (Claude: key 3 fog toggle; user, full run, in real Chrome) | Dropped by the user, not tested |
| 10 | Volume slider changes the volume | OK (user, full run) | Dropped by the user, not tested |
| 11 | Esc releases the mouse; a click captures it again (a second click may be needed) | OK (user, full run) | Dropped by the user, not tested |
| 12 | Panel closed with Tab leaves the mouse released until the next click | OK (user, full run) | Dropped by the user, not tested |
| 13 | Exit door ending plays and Enter restarts | OK (user, real Chrome) | Dropped by the user, not tested |
| 14 | Being caught fades out and restarts | OK (user, full run) | Dropped by the user, not tested |
| 15 | HUD, panel and ending screen fit at about 1024 x 600 and in fullscreen | OK (user, full run) | Dropped by the user, not tested |
| 16 | Footsteps, groans and drips are audible and panned; no crackle | OK (user, full run) | Dropped by the user, not tested |
| 17 | Frame rate (see below) | OK: 60 fps at 1280x631 (Claude, real Chrome, rAF count over 2 s; confirmed by the user in real Chrome) | Dropped by the user, not tested |
| 18 | Browser console has no errors or shader messages | OK (Claude, real Chrome console: shader compile, no WebGL errors; confirmed by the user in real Chrome) | Dropped by the user, not tested |
| C | Controls card shows at start; first click closes it and captures the mouse; no pointer-lock error in the console before that click | Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build, not item by item) | Dropped by the user, not tested |
| D | Tab panel shows the Controls line and fits at about 1024 x 600 | Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build, not item by item) | Dropped by the user, not tested |
| E | Prologue plays: title, sinking shot, text lines, then the controls card; a click or Esc skips; audio starts after the title click; frame rate during the sinking shot is acceptable | Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build, not item by item). Not covered by that check, so still NOT VERIFIED: the frame rate number, the balance by ear, Day 1 audio after the prologue | Dropped by the user, not tested |
| F | Recheck after the Chrome-check fixes (task 14): after the prologue the corridor is visible and moves, then press 4 twice (post pass off, then on) and the corridor stays correct | Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build, not item by item) | Dropped by the user, not tested |
| G | Prologue shots and sound (tasks 14 and 15): deck shot for 6 s with rain and waves; a hard cut; one bolt and one flash with the thunder crack at 7.5 s, clearly louder than before (+7.23 dB RMS over the `1a2d75e` build, measured offline) and not clipped; the rain keeps falling until the picture ends (fades from 16.2 s to 16.5 s, in step with the picture); the sea at the exterior rougher (0.8 to 1.6 m over 8 to 16 s, sharper crests, whitecap specks) with foam at the waterline and white water over the decks; the surf layer rising over 8 to 16 s; the groan as the ship goes down upright; waves and rain loops without a gap; fade to black from 18.0 to 19.5 s, black until 20.0 s, before the text, with the drone continuing through the fade; silence of the prologue sounds after a skip; Day 1 audio and the corridor bed audible after the prologue; frame rate and the hitch at the cut acceptable. History: the earlier row asked for the flash and crack at 5 s. Loudness balance by ear and the look of the whitecaps and foam are NOT VERIFIED. Change request 3 (task 16) adds: swells that read as hills (dark troughs, lighter crests) with horizon waviness rising from about 1 m at 8 s to over 10 m at 16 s and 3 silhouette bumps from 12 s; three breakers at 10.5, 12.5 and 14.5 s with wash on deck, hull spray and a final surge; the lower half of the picture hidden about 70% of 11 to 14.5 s and the hull top fully hidden from about 14.8 s; hashed 0.25 m foam cells and hashed 0.4 m whitecaps (no polka-dot pattern). Known visual limits to expect: the breakers read as a white foam band at the waterline, not a curl; the spray is small; the closing wall at 16 s still has a straight V ridge; the cliffs block the centre of the horizon (the user chose to leave them); the underwater frames at 16.5 s are dark (luminance 2.7). Sound is unchanged in level (no crash added). Before the user's overall check, every item in this sentence was NOT VERIFIED in a browser. | Checked by the user in Chrome on the da88e97 build (v1.0.0): looks OK (the user's overall check of the whole build, not item by item). Not covered by that check, so still NOT VERIFIED: the frame rate number, the balance by ear, Day 1 audio after the prologue. The user did not report the loudness balance, the look of the whitecaps and foam, or any other single item. | Dropped by the user, not tested |

Note on the pointer-lock error: the startup capture attempt logs a pointer-lock error before the first click. This is harmless and expected in a browser without a user gesture. Real Chrome: the first click captures the mouse (check B, OK). Firefox: dropped by the user, not tested.

Chrome: the checklist passed in full in real Chrome (user, full run), with the cells above attributed to who checked them. An automated click from the Chrome extension raised `WrongDocumentError` for pointer lock because that window was not focused; the user's own click locks correctly. Not a game bug.

Firefox dropped by the user, not tested.

### Partial check: Chromium-based in-app browser, local server (Claude, scratch export with the one-line fix)

This browser refuses pointer lock, so pointer lock and audio could not be checked. Every other row stays `NOT VERIFIED` until you check it.

| Check | Result |
|---|---|
| Loads (WebGL 2, single-threaded) | OK |
| Renders (PS1 look) | OK |
| Tab opens the quirk panel | OK |
| Key 3 toggles fog live | OK |
| Pointer lock | NOT VERIFIED (this browser refuses it) |
| Audio | NOT VERIFIED |
| All other rows | NOT VERIFIED |

Frame rate: in Chrome use DevTools, `More tools > Rendering > Frame Rendering Stats`. Report the number
you see while walking a corridor with the stalker active. Target is 60 fps.

## Held fallbacks (apply only with your approval, only after a browser report)

None of these is applied. Each needs a browser report first, then your approval.

| Fallback | Apply when | What changes |
|---|---|---|
| Stretch: set `display/window/stretch/mode="canvas_items"` and `display/window/stretch/aspect="keep"` in `project.godot` | The HUD or the quirk panel is the wrong size or cut off in the browser (checks 15, 18) | Changes the desktop HUD look too. `test_web_export_config.gd` asserts there are no `display/window` keys, so it must be updated in the same change. |
| Tab swallow: a `html/head_include` snippet that calls `preventDefault` for Tab | Tab moves focus off the canvas or the panel does not open (check 8) | Adds an inline script to the page |
| Audio unlock: a click-to-start prompt, or stream playback on the five 3D emitters | No sound after the first click, or 3D panning is wrong (checks 3, 16) | Adds a start screen, or changes the audio playback mode of the emitters |

## Performance fallbacks

Apply only if you report a frame rate below 60. Take the next unused item, one at a time, with your
approval.

| Order | Change | Look impact |
|---|---|---|
| 1 | Reduce the number of shadow-casting lights | Fewer shadows in some rooms |
| 2 | Turn off shadows on the flashlight `SpotLight3D` | The beam no longer casts shadows |
| 3 | Reduce `omni_range` or the light count per segment | Smaller or fewer pools of light |
| 4 | Reduce simultaneous audio emitters (`MAX_POSITIONAL_PLAYERS` is 6) if the single-threaded mix causes frame spikes | Fewer sounds at once |
| 5 | Cap `Engine.max_fps` at 60 | None on a 60 Hz display |
| 6 | Lower the `PS1Viewport` internal resolution below 320 x 240 | Changes the PS1 look. Last resort. |

No fallback changes resolution, snap, quantize, dither or fog values without your approval.

## Hackathon submission checklist

| Item | Owner |
|---|---|
| Repository public, MIT licence visible | User (the Agent prepares the licence file) |
| `.kiro/` committed and not in `.gitignore` | Agent checks |
| Web build live and linked | User uploads or enables Pages; the Agent prepares the build and the README placeholder |
| Pre-hackathon note and third-party disclosure | In the root `README.md`, User reviews |
| Demo video | User (out of scope for this spec) |
| Write-up | User |
| Social post | User (out of scope) |
| Blog post | User (out of scope) |

Rules for the video, social post and blog post are in `.kiro/steering/hackathon.md`.

## Release tag `v1.0.0`

- The tag is created only after you report that the browser checklist passed.
- It is created on 2 December. If you report a pass on another date, no tag is made.
- The Agent creates a local annotated tag on the commit you name, after checking that `plugin.cfg` reads
  `version="1.0.0"` and that the commit exists.
- The Agent never pushes the tag. Pushing is yours: `git push origin v1.0.0`.
- Until then `git tag -l v1.0.0` prints nothing.

## Godot Asset Library

Not part of this release. The addon zip layout (`addons/ps1_resurrect/...`) and its `LICENSE` are
compatible with a later submission.

## Risks

- Pointer lock inside an iframe (itch.io only). Pages is the primary link.
- Tab may move browser focus. See the Tab fallback.
- Browsers start audio only after a gesture. Ambience may be silent until the first click.
- Some browsers refuse a new pointer lock for about a second after Esc.
- The engine wasm is about 38 MB, so the first load is slow on a poor connection.
- The no-threads template mixes audio on the main thread, which can cause crackle on a frame spike.
- Shader precision on mobile GPUs is not tested. Mobile is out of scope.
- Every publish with a changed `index.wasm` adds about 40 MB to the `gh-pages` history.
- Day 1 audio now starts at the corridor reveal inside `_process`, not on a click. Check in Chrome that Day 1 audio plays after the prologue, including after an Esc skip from the title. NOT VERIFIED.
- The local export of feature/clue-note (task 14) was not published; gh-pages is unchanged (da88e97). The Chrome check of the clue note (readable, no font fallback boxes, frame rate) is pending. NOT VERIFIED.
