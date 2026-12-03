# Requirements Document

## Introduction

The `web-export-and-addon-release` feature has two deliverables that turn the finished Day 1 game and the
`ps1_resurrect` addon into things other people can use.

**A. Web export of the showcase game.** A single-threaded Godot 4.7.2 web export of *Atlantis: Lost Souls*
(Compatibility renderer, no special server headers, no SharedArrayBuffer, no network calls) that judges can
play in one click, plus the scripts and checklists to build, size-check, serve and verify it, and a script that publishes the
export to a separate `gh-pages` branch for GitHub Pages (the primary host). The build output is never
committed on `main` or on a feature branch.

**B. Addon release of `ps1_resurrect`.** The addon becomes a drop-in package: version 1.0.0 manifest, MIT
licence, changelog, a README that explains the install steps, the `PS1Settings` resource, every quirk with
its hardware cause, the `PS1Viewport` node and the API, an addon-only zip, a check that the addon does not
depend on game code, and a smoke test that loads the zip in an empty Godot 4.7.2 project.

**What this spec found in the repository (verified before writing):**
- `game/export_presets.cfg` does not exist, and `.gitignore` ignores `export_presets.cfg`.
- The User has installed the Godot 4.7.2 export templates: all 8 web zips are in
  `%APPDATA%\Godot\export_templates\4.7.2.stable`. A User-run no-threads test export measured about 40 MB
  (`index.wasm` 39.5 MB, `index.pck` 0.6 MB). The template gate is cleared; the export script keeps its
  missing-template check as a safety.
- The branch is level with `origin/main`; the quirk toggle menu (PR #9) and this spec (PR #10) are merged.
- `game/project.godot` has no `display/window` section: the window is the Godot default 1152x648 with
  stretch mode disabled. The HUD uses edge and centre anchors; the quirk panel is about 680 x 284 px.
- `project.godot` is the only place that defines the 12 `ps1_*` shader globals (`[shader_globals]`). The
  addon shaders use `global uniform`, so a project that only copies `addons/ps1_resurrect/` has no such
  globals and the shaders do not compile. This is a drop-in blocker, handled by Requirement 12.
- The root `LICENSE` reads `Copyright (c) 2026 <YOUR NAME>` (the User has decided the holder is `aq1608`, with
  no email address anywhere). There is no root `README.md` on any branch
  (`main` holds only `.gitignore`, `.kiro`, `AGENTS.md`, `LICENSE`, `docs.md`, `docs`, `game`, `gdlintrc`,
  `kiro-brief.md`). The root README is therefore created, not updated.
- The addon has no `LICENSE`, no `CHANGELOG`, `plugin.cfg` says `version="0.1.0"`, and the addon already
  ships a small `demo/` folder (two scenes, one script pair, one texture).
- The game code contains no `user://` access and no network classes (searched `game/lost_souls`).
- **Blocker found after the first publish (by the User):** `game/project.godot` has no `run/main_scene` under
  `[application]`, so the web build shows only "Can't run project: no main scene defined" and the first
  `gh-pages` commit (source `030f268`) cannot start the game. Requirements 24 and 25 fix and republish it. A
  scratch export with the one line `run/main_scene="res://lost_souls/level/day1_scene.tscn"` was run by Claude
  in a Chromium-based in-app browser: it loaded (WebGL 2, single-threaded), the PS1 look rendered, Tab opened
  the quirk panel and key 3 toggled fog live. Pointer lock and audio are NOT VERIFIED, because that browser
  refuses pointer lock. The startup capture attempt logs a pointer-lock error before the first click (harmless
  in that browser); the User must check in real Chrome and Firefox that the first click still captures.
- The feature branch `feature/web-export-and-addon-release` is already on `origin` (at `f42ce83`). The local
  `gh-pages` branch is not on `origin` yet.
- Every web, audio-in-browser and pointer-lock item in `docs/progress.md` is marked NOT VERIFIED.

**Builds on (consumed unchanged):** every earlier spec. This spec edits no game scene and no game script.
The only game-folder files it adds are `game/export_presets.cfg`, new tests under `game/tests/`, and (if
the user approves a fallback in Requirement 10, the Tab fallback in Requirement 7 or the stretch-mode
fallback in Requirement 6) a named settings change. It edits the addon only for release files, `plugin.cfg`, `plugin.gd` and one new script
(`ps1_globals.gd`).

**Who does what.** The Agent can write files, run `godot --headless` exports and tests, build zips
locally, run scripts, and create and commit the local `gh-pages` branch. Only the User can run a browser,
push `gh-pages`, enable Pages in the repository settings, upload to itch.io, make the repository public,
confirm the browser checklist and push the release tag. Every step that needs the User is a named gate. Nothing the User must do is ever reported as done by the Agent.

## Glossary

- **Agent**: Kiro (or Claude in its review role) working in this repository with file, shell and headless
  Godot access. It cannot run a browser or a windowed GPU session on behalf of the User.
- **User**: The project owner, the only person who can run a browser, push `gh-pages`, upload builds,
  change repository settings and confirm the Browser_Checklist.
- **Game**: The Godot project in `game/`, the showcase *Atlantis: Lost Souls*.
- **Addon**: The folder `game/addons/ps1_resurrect/`.
- **Web_Preset**: The export preset named `Web` (platform Web) stored in `game/export_presets.cfg`.
- **Export_Templates**: The Godot 4.7.2 stable export templates. The Web_Preset needs the file
  `web_nothreads_release.zip` in `%APPDATA%\Godot\export_templates\4.7.2.stable\`.
- **Template_Check**: The check in `export_web.ps1` that the Export_Templates exist. The User has installed
  them, so the check is a safety that stops the script with exit code 2 if the files are ever missing
  (Requirement 2).
- **Web_Build**: The folder `build/web/` at the repository root produced by the export, holding
  `index.html`, `index.js`, `index.wasm`, `index.pck` and the icon and worklet files Godot writes.
- **Itch_Zip**: `build/atlantis-lost-souls-web.zip`, the Web_Build zipped with `index.html` at the zip root.
  Used only for the optional itch.io upload.
- **Export_Set**: The only files allowed on the `gh-pages` branch: `index.html`, `index.js`, `index.wasm`,
  `index.pck`, the icon, worklet and other `index.*` files Godot writes (names matching
  `index(.<part>)*.(html|js|wasm|pck|png)`), and `.nojekyll`. No folder, no source, no document.
- **Gh_Pages_Branch**: The git branch `gh-pages`, an orphan branch holding only the Export_Set. GitHub Pages
  serves it from the branch root.
- **Publish_Script**: `tools/publish_web.ps1`, which updates the Gh_Pages_Branch from `build/web/` through a
  temporary git worktree.
- **Release_Scripts**: The PowerShell scripts in the new repository folder `tools/`: `export_web.ps1`,
  `publish_web.ps1`, `package_addon.ps1`, `addon_smoke.ps1`, plus `tools/addon_smoke/smoke_check.gd`.
- **Web_Doc**: The new file `docs/web-build.md` holding the gate instructions, the shader review, the
  browser checklist with its results table, the fallback list and the risks.
- **Size_Budget**: The numbers in Requirement 5: Web_Build at most 50 MB, `index.pck` at most 8 MB, and
  Itch_Zip at most about 15 MB (provisional, to be measured at the first export).
- **Browser_Checklist**: The User-run list in Requirement 9. Every result starts as NOT VERIFIED.
- **PS1_Globals**: The new addon script `ps1_globals.gd` (`class_name PS1Globals`) holding the 12 shader
  global definitions and the function that registers the missing ones.
- **Shader_Globals_Block**: The `[shader_globals]` section of `game/project.godot`.
- **Addon_Zip**: `build/ps1_resurrect-<version>.zip`, containing only `addons/ps1_resurrect/...`.
- **Empty_Project_Smoke**: The script `tools/addon_smoke.ps1` that builds a temporary Godot project under
  the operating-system temp folder, unpacks the Addon_Zip into it and exercises the addon.
- **Boundary_Test**: The gdUnit4 test `game/tests/test_addon_boundary.gd` that fails when any addon file
  refers to game code.
- **Copyright_Holder**: The name `aq1608`, chosen by the User. It replaces `<YOUR NAME>` in `LICENSE` and
  appears in the addon `plugin.cfg` author, README and CHANGELOG. No email address appears anywhere.
- **Godot_Binary**: The Godot 4.7.2 stable executable, passed to scripts by `-Godot <path>` or the
  `GODOT_PATH` environment variable. No script hard-codes a user path.
- **Baseline_Suite**: The gdUnit4 suite on `main` when the work starts (315 tests at commit `6d1853b`; the
  Agent counts it again before the first task), with 0 failures and 0 orphans.

- **Main_Scene**: The scene `res://lost_souls/level/day1_scene.tscn` (file `game/lost_souls/level/day1_scene.tscn`),
  named by `run/main_scene` under `[application]` in `game/project.godot`.
- **Main_Scene_Guard**: The check in `export_web.ps1` that `run/main_scene` is present and names an existing
  file. It exits with code 8 when the check fails (Requirement 24).

## Requirements

### Requirement 1: Web export preset

**User Story:** As a developer, I want a committed Web export preset, so that anyone with the templates can
reproduce the same single-threaded build from a clean clone.

#### Acceptance Criteria

1. THE Web_Preset SHALL be named `Web`, use platform `Web`, and be stored in `game/export_presets.cfg`.
2. THE Web_Preset SHALL set `variant/thread_support` to false and `variant/extensions_support` to false, so
   the export uses the single-threaded template and needs no `Cross-Origin-Opener-Policy` or
   `Cross-Origin-Embedder-Policy` header.
3. THE Web_Preset SHALL use `export_filter="all_resources"` with an `exclude_filter` that covers
   `tests/*`, `addons/gdUnit4/*`, `reports/*`, `addons/ps1_resurrect/demo/*` and `*.md`.
4. THE Web_Preset SHALL set `export_path` to `../build/web/index.html`.
5. THE Web_Preset SHALL set `html/canvas_resize_policy` to 2 (adaptive), `html/focus_canvas_on_start` to
   true and `progressive_web_app/enabled` to false, and SHALL leave `html/custom_html_shell`,
   `html/head_include`, `custom_template/debug`, `custom_template/release` and the encryption key empty.
6. THE repository SHALL track `game/export_presets.cfg`, and `.gitignore` SHALL no longer ignore
   `export_presets.cfg` while it keeps ignoring `build/`.
7. THE `test_web_export_config.gd` test SHALL parse `game/export_presets.cfg` and `game/project.godot` and
   fail when any criterion 1 to 5 value differs, when `rendering_method` is not `gl_compatibility`, or when
   the autoload list differs from exactly `GameState` and `AudioManager`.

### Requirement 2: Export template check

**User Story:** As the project owner, I want the export to stop with clear instructions if the templates
are ever missing, so that no template is downloaded or installed without my decision.

The User has installed the 4.7.2 web templates, so this check is a safety. Export tasks are not blocked.

#### Acceptance Criteria

1. IF the folder `%APPDATA%\Godot\export_templates\4.7.2.stable\` does not contain
   `web_nothreads_release.zip`, THEN THE `export_web.ps1` script SHALL exit with code 2 before it
   starts an export and SHALL print the Template_Check instructions.
2. THE Template_Check instructions SHALL name the menu path `Editor > Manage Export Templates`, the choice
   `Download and Install` (or `Install From File` with the file `Godot_v4.7.2-stable_export_templates.tpz`
   from the official Godot 4.7.2 release page), the target folder and the expected file name.
3. THE Template_Check instructions SHALL tell the User to compare the downloaded `.tpz` against the checksum
   listed for it in the `SHA512-SUMS.txt` file published with the 4.7.2 release, and the Agent SHALL NOT
   write or guess a checksum value in any document.
4. IF the templates folder holds only other versions, THEN THE script SHALL list the versions it found and
   SHALL still refuse to export.
5. IF `Godot_Binary --version` does not start with `4.7.2.stable`, THEN THE script SHALL refuse to export and
   SHALL print the version it found.
6. THE Agent SHALL NOT download, install or unpack export templates, and SHALL NOT install any addon or
   MCP server.

### Requirement 3: Headless export

**User Story:** As a developer, I want one command that imports, exports and checks the build, so that the
export is repeatable and does not depend on the editor.

#### Acceptance Criteria

1. WHEN the Template_Check passes and `tools/export_web.ps1` runs, THE script SHALL run
   `Godot_Binary --headless --path game --import`, then
   `Godot_Binary --headless --path game --export-release "Web" ../build/web/index.html`.
2. THE script SHALL empty `build/web/` before exporting and SHALL never delete anything outside `build/`.
3. WHEN the export finishes with exit code 0, THE script SHALL verify that `build/web/index.html`,
   `index.js`, `index.wasm` and `index.pck` exist.
4. IF the export exit code is not 0 or a required file is missing, THEN THE script SHALL exit non-zero and
   print the last 40 lines of Godot output.
5. THE script SHALL take the Godot_Binary from `-Godot` or `GODOT_PATH` and SHALL fail with a message when
   neither is set.
6. THE script SHALL run on Windows PowerShell 5.1 and PowerShell 7.
7. THE script SHALL accept a `-TemplateRoot` parameter (default `%APPDATA%\Godot\export_templates`) so that
   the exit-2 path can be tested against an empty temporary folder without touching the installed templates.

### Requirement 4: Hosting layout

**User Story:** As a judge, I want to open one link and play, so that I do not install anything.

GitHub Pages is the primary host. itch.io is optional and only if time allows after Pages works.

#### Acceptance Criteria

1. WHEN the export has passed the checks, THE script SHALL create the Itch_Zip with `index.html` at the zip
   root and every entry name written with forward slashes, unless `-SkipZip` is given.
2. THE script SHALL write an empty `.nojekyll` file into `build/web/` and SHALL NOT put it in the Itch_Zip.
3. THE Web_Build SHALL be hostable from any static server root without extra response headers.
4. THE repository SHALL keep `build/` ignored on `main` and on every feature branch, and the web export
   SHALL reach the Gh_Pages_Branch only through the Publish_Script (Requirement 22). `docs/` SHALL NOT be
   used as the GitHub Pages source because it holds the project notes.
5. THE Web_Doc SHALL give the GitHub Pages steps as User actions: push `gh-pages` (the script's `-Push`
   switch or `git push origin gh-pages`), then enable Pages in the repository settings with source
   `Deploy from a branch`, branch `gh-pages`, folder `/ (root)`.
6. WHERE the User chooses to also use itch.io, THE Web_Doc SHALL give the steps to upload the Itch_Zip as an
   HTML project, set the viewport to 1152 x 648, enable the fullscreen button and leave the
   SharedArrayBuffer option off, marked as an optional User action that is done only after the Pages build
   works and only if time allows.

### Requirement 5: Size budget and pack contents

**User Story:** As a judge on a laptop, I want the game to load quickly, so that I reach the first corridor
without waiting.

#### Acceptance Criteria

1. THE Web_Build SHALL be at most 50 MB in total and `index.pck` SHALL be at most 8 MB. THE Itch_Zip SHALL
   be at most about 15 MB, a provisional figure derived from the measured `index.wasm` size (39.5 MB in the
   User's test export) on the assumption that the wasm compresses well. The zip figure is to be measured at
   the first export, not assumed.
2. WHEN the export finishes, THE script SHALL print a table of each file size, the Web_Build total, the
   Itch_Zip size and the `index.pck` size, and SHALL exit non-zero when any Size_Budget number is exceeded.
   IF the measured Itch_Zip is above 15 MB while the other numbers hold, THEN THE Agent SHALL report the
   measured size and ask the User whether to raise the zip number, and SHALL NOT raise it alone.
3. WHEN the export finishes, THE script SHALL scan `index.pck` for the path fragments `gdUnit4`, `res://tests`,
   `reports/` and `ps1_resurrect/demo` and SHALL exit non-zero when any is found.
4. IF a Size_Budget number is exceeded, THEN THE Agent SHALL report the largest contributors and SHALL NOT
   change an asset, a texture size or the look to fit the budget without the User's approval.
5. THE Agent SHALL record the measured numbers in `docs/progress.md` and SHALL NOT quote an estimate as a
   measurement.
6. WHEN the first real export finishes, THE Agent SHALL compare the measured total and `index.pck` size
   with the 50 MB and 8 MB numbers and with the User's test export (about 40 MB, wasm 39.5 MB, pck 0.6 MB),
   and SHALL report any difference.

### Requirement 6: Canvas and window behaviour

**User Story:** As a player, I want the game and the quirk panel to fit my browser window, so that nothing
is cut off.

#### Acceptance Criteria

1. THE Game SHALL keep its current window settings (1152x648, stretch mode disabled) for the first web
   build, and THE Agent SHALL NOT add a `display/window` entry unless the User asks for the held fallback
   of criterion 6.
2. WHILE the browser canvas is at least 700 x 300 CSS pixels, THE quirk panel SHALL be fully visible and
   centred.
3. WHEN the canvas is resized, THE `PS1Viewport` SHALL keep the 4:3 image centred with letterbox bars, as
   it already does on desktop.
4. THE Web_Doc SHALL record the facts for the User: no `display/window` settings exist, the HUD is
   edge-anchored, and text does not scale with the canvas because stretch is disabled.
5. THE Browser_Checklist SHALL include resizing the browser window to about 1024 x 600 and to fullscreen
   and checking the HUD, the panel and the ending screen.
6. IF the User reports that the HUD or the quirk panel is the wrong size in the browser, THEN THE Agent SHALL
   propose the held fallback `display/window/stretch/mode="canvas_items"` with
   `display/window/stretch/aspect="keep"`, state that it changes the desktop HUD look, and apply it only
   after the User approves. The fallback is recorded in the Web_Doc and is not applied in this spec.

### Requirement 7: Browser input and audio

**User Story:** As a player in a browser, I want mouse-look, the Tab panel and sound to work after my first
click, so that the game behaves as it does on desktop.

#### Acceptance Criteria

1. WHEN the User clicks the canvas while the mouse is not captured, THE Game SHALL capture the mouse
   through the existing click-to-capture code, which the browser grants as pointer lock.
2. WHEN the User presses Esc while the mouse is captured, THE browser SHALL release pointer lock, and WHEN
   the User presses Tab THE quirk panel SHALL toggle without the browser moving focus off the canvas.
3. WHEN the quirk panel closes, THE Game SHALL leave the mouse released until the next click.
4. WHEN the first click or key press reaches the page, THE Game SHALL start audible audio (ambience first).
5. IF the browser check shows that Tab moves focus away from the canvas, THEN THE Agent SHALL propose the
   fallback in the Web_Doc (a `head_include` snippet that calls `preventDefault` for Tab) and SHALL apply it
   only after the User approves, because it adds an inline script to the page.
6. IF the browser check shows that audio does not start after the first click, THEN THE Agent SHALL propose
   the fallbacks in the Web_Doc (a click-to-start prompt, or stream playback on the five 3D emitters) and
   SHALL apply one only after the User approves.
7. THE Agent SHALL NOT edit any `game/lost_souls/` script or scene for criteria 1 to 6 unless the User has
   approved a named fallback.

### Requirement 8: Shader review for WebGL2

**User Story:** As a developer, I want every PS1 shader checked against what the Compatibility renderer
does in a browser, so that a black screen is caught early.

#### Acceptance Criteria

1. THE Agent SHALL review `ps1_surface.gdshaderinc`, `ps1_surface.gdshader`,
   `ps1_surface_pixel_lit.gdshader`, `ps1_post.gdshader` and `game/lost_souls/level/ps1_ship_surface.gdshader`
   and SHALL record one row per feature in the Web_Doc.
2. THE review SHALL cover: the `global uniform` types (bool, vec2, color, float); the clip-space vertex snap
   and its float precision; the `flat` integer varying in `ps1_ship_surface.gdshader`; the constant integer
   array indexed at run time in `ps1_post.gdshader`; `filter_nearest` and `repeat_enable` samplers; the
   `ViewportTexture` that `PS1Viewport` binds in code; the absence of `hint_screen_texture`; `vertex_lighting`
   with the 8-lights-per-mesh limit; and `discard` under `alpha_cutout`.
3. THE Web_Doc SHALL label each row either `Reviewed by reading` or `Verified in browser`, and every row
   starts as `Reviewed by reading`.
4. THE Agent SHALL NOT state that a shader works in a browser until the User reports it.
5. IF the User reports a shader error from the browser console, THEN THE Agent SHALL record the exact
   message in `docs/progress.md` and SHALL stop for the User's decision.
6. THE Web_Doc SHALL state that `--headless` runs use a dummy renderer, so a headless export and a
   headless test run cannot compile shaders and prove nothing about them.

### Requirement 9: Local test server and Browser_Checklist

**User Story:** As the project owner, I want a short list to run in a browser, so that I can confirm the
web build before I publish it.

#### Acceptance Criteria

1. THE Web_Doc SHALL give the local server command `python -m http.server 8080 --directory build/web`,
   which sends no special headers, and the address `http://localhost:8080/`.
2. THE Browser_Checklist SHALL cover, for Chrome and for Firefox: the page loads and the loading bar
   completes; click to start; mouse look; walking the corridors; the flashlight (F); the stalker appears
   and vanishes in the beam; Tab opens the panel with live state; keys 1 to 6 toggle each quirk; the volume
   slider; the exit door ending and the Enter restart; a catch and its restart; frame rate; and the
   browser console.
3. THE Browser_Checklist SHALL ask the User to confirm that `crossOriginIsolated` is false in the console
   and that no `SharedArrayBuffer` error appears, which shows that the build is single-threaded.
4. THE Browser_Checklist SHALL ask the User to read the frame rate with the browser's own frame statistics
   (for example Chrome DevTools, More tools, Rendering, Frame Rendering Stats) and to report it for a
   mid-range laptop.
5. THE Web_Doc SHALL hold a results table with one row per checklist item and per browser, and every cell
   SHALL read `NOT VERIFIED` until the User reports a result.
6. THE Agent SHALL record browser results in `docs/progress.md` only in the words the User reports and
   SHALL NOT mark an item as passed on its own.

### Requirement 10: Performance fallback list

**User Story:** As the project owner, I want an ordered list of cuts, so that a slow browser has a plan
that does not silently change the look.

#### Acceptance Criteria

1. THE Web_Doc SHALL list the fallbacks in this order, each with the setting to change and the look it
   changes: (1) reduce the number of shadow-casting lights; (2) turn off shadows on the flashlight
   `SpotLight3D`; (3) reduce `omni_range` or the light count per segment; (4) reduce the number of audio
   emitters playing at once (`MAX_POSITIONAL_PLAYERS` is 6) if the single-threaded audio mix causes
   frame spikes; (5) cap `Engine.max_fps` at 60 so a fast display does not render more than needed;
   (6) lower the `PS1Viewport` internal resolution below 320x240, which changes the look and is the
   last resort.
2. WHILE the User has not reported a frame rate below 60, THE Agent SHALL NOT apply any fallback.
3. IF the User reports a frame rate below 60, THEN THE Agent SHALL propose the next unused fallback, state
   its look impact, and apply it only after the User approves.
4. THE Agent SHALL NOT change the PS1 look (resolution, snap, quantize, dither, fog values) as a fallback
   without the User's approval.

### Requirement 11: Addon manifest and licence

**User Story:** As an indie developer, I want the addon to carry its own version, licence and changelog,
so that I can drop it into my project and know what I am using.

#### Acceptance Criteria

1. THE `plugin.cfg` SHALL set `version="1.0.0"`, keep `script="plugin.gd"`, set `author="aq1608"`, and
   carry a one-sentence `description`.
2. THE Addon SHALL contain a `LICENSE` file with the MIT text and the Copyright_Holder `aq1608`, and the root
   `LICENSE` SHALL carry the same holder: `Copyright (c) 2026 aq1608`.
3. THE root `LICENSE`, the Addon `LICENSE`, `plugin.cfg`, the Addon `README.md` and the Addon `CHANGELOG.md`
   SHALL contain neither the text `<YOUR NAME>` nor an email address.
4. THE Addon `CHANGELOG.md` SHALL be in Keep a Changelog form with a `[1.0.0]` entry dated with the
   system date when the entry is written, listing the eight quirks, `PS1Settings`, `PS1Viewport`,
   `PS1Math`, the globals registration and the demo scenes.
5. IF `<YOUR NAME>` or an email address (the pattern `name@domain.tld`) appears in the root `LICENSE` or in
   any file under the Addon folder, THEN THE `package_addon.ps1` script SHALL exit with code 7 and name the
   file and line, and THE `test_addon_release_files.gd` test SHALL fail. GDScript annotations such as
   `@tool` and `@export` are not email addresses and SHALL NOT trigger the guard.
6. THE `package_addon.ps1` script SHALL need no placeholder switch.

### Requirement 12: Drop-in shader globals

**User Story:** As an indie developer, I want to enable the plugin and have it work, so that I do not have
to copy a settings block by hand.

#### Acceptance Criteria

1. THE PS1_Globals SHALL define the 12 shader globals `ps1_snap_enabled`, `ps1_snap_resolution`,
   `ps1_affine_enabled`, `ps1_fog_enabled`, `ps1_fog_color`, `ps1_fog_near`, `ps1_fog_far`,
   `ps1_post_enabled`, `ps1_quant_enabled`, `ps1_quant_levels`, `ps1_dither_enabled` and
   `ps1_dither_strength`, each with its type and default.
2. FOR ALL 12 globals, THE PS1_Globals definition SHALL equal the matching entry in the Shader_Globals_Block
   of `game/project.godot` in type and value (parity check).
3. WHEN the User enables the plugin in the editor, THE `plugin.gd` script SHALL add every missing global to
   `ProjectSettings` as `shader_globals/<name>`, register it with the running editor, and save the project
   settings.
4. WHEN a global already exists, THE `plugin.gd` script SHALL leave its value unchanged.
5. WHEN the User disables the plugin, THE `plugin.gd` script SHALL leave the globals in place, because user
   materials may still use them, and THE README SHALL say so.
6. THE README SHALL give the manual fallback: the exact `[shader_globals]` block to paste into
   `project.godot`.
7. THE PS1_Globals SHALL contain a pure function that returns the definitions missing from a given list of
   names, so that gdUnit4 can test it without an editor.

### Requirement 13: Addon README

**User Story:** As an indie developer, I want one README that tells me how to install and use the addon,
so that I get the PS1 look without reading the source.

#### Acceptance Criteria

1. THE Addon `README.md` SHALL contain these sections in order: what it is, install steps, enabling the
   plugin, quick start, the `PS1Settings` resource, the quirks table, the `PS1Viewport` node, materials,
   API, known limits, requirements, licence, and a screenshots placeholder list.
2. THE install steps SHALL cover copying `addons/ps1_resurrect/` into the project, enabling the plugin under
   `Project > Project Settings > Plugins`, the Compatibility renderer, and the globals note of Requirement 12.
3. THE quirks table SHALL list each of the eight quirks (vertex jitter, texture warping, Gouraud lighting,
   blocky textures, colour banding, dithering, low resolution, depth cueing) with its `PS1Settings` field,
   its hardware cause and its range, matching `ps1-fidelity.md` and `ps1_settings.gd`.
4. THE API section SHALL list the public members of `PS1Settings` (`apply`, `apply_to`), `PS1Viewport`
   (`content_root`, `internal_resolution`, `post_enabled`, `letterbox_color`), `PS1Math` and `PS1Globals`,
   as they exist in the code.
5. THE screenshots placeholder list SHALL name each missing image with the file name, the scene to capture
   and the setting state, and SHALL NOT embed an image that does not exist.
6. THE README SHALL repair the characters that currently display as `â€”` and `Ã©` (UTF-8 text saved with
   the wrong encoding) and SHALL be saved as UTF-8 without a byte order mark.
7. THE README SHALL state the known limit that z-buffer and polygon-sorting emulation are not recreated.
8. THE README licence section SHALL name the MIT licence and the holder `aq1608` and SHALL contain no email
   address.

### Requirement 14: Addon boundary check

**User Story:** As the addon author, I want a test that fails when the addon refers to game code, so that
the addon stays reusable.

#### Acceptance Criteria

1. THE Boundary_Test SHALL read every `.gd`, `.tscn`, `.tres`, `.gdshader` and `.gdshaderinc` file under
   `res://addons/ps1_resurrect/` and SHALL fail when any contains `res://lost_souls`, `res://tests`, or
   the whole words `GameState`, `AudioManager`, `Day1Scene`, `Player`, `Stalker` or `Flashlight`.
2. THE Boundary_Test SHALL fail when any `res://` path in an addon file points outside
   `res://addons/ps1_resurrect/`.
3. IF a violation is found, THEN THE Boundary_Test SHALL report the file and line number.
4. THE Boundary_Test SHALL include a self-test on an in-memory string that proves the matcher catches a
   violation and accepts a clean file.

### Requirement 15: Addon-only zip

**User Story:** As an indie developer, I want one zip I can unpack into my project, so that I get the
addon and nothing else.

#### Acceptance Criteria

1. WHEN `tools/package_addon.ps1` runs, THE script SHALL create `build/ps1_resurrect-<version>.zip`, with
   `<version>` read from `plugin.cfg`, and every entry SHALL start with `addons/ps1_resurrect/`.
2. THE Addon_Zip SHALL contain `plugin.cfg`, `plugin.gd`, the scripts, `shaders/`, `nodes/`, `demo/`,
   `README.md`, `LICENSE`, `CHANGELOG.md` and the `.uid` and `.import` files that sit beside them.
3. THE Addon_Zip SHALL NOT contain any file from `game/lost_souls/`, `game/tests/`, `game/addons/gdUnit4/`,
   `game/reports/` or `game/.godot/`.
4. THE script SHALL run the Boundary_Test logic on the file list (no entry outside the addon folder) and
   SHALL print the entry count, the zip size and its SHA-256.
5. THE script SHALL be committed in `tools/`, the Addon_Zip SHALL NOT be committed, and every entry name
   SHALL use forward slashes.
6. IF `<YOUR NAME>` or an email address appears in the root `LICENSE` or in a text file of the Addon, THEN
   THE script SHALL exit with code 7 before it writes the zip (Requirement 11.5).

### Requirement 16: Empty-project smoke test

**User Story:** As the addon author, I want proof that the zip works in a project that has no game,
so that "drop-in" is tested, not assumed.

#### Acceptance Criteria

1. WHEN `tools/addon_smoke.ps1` runs, THE script SHALL create a new folder under the operating-system temp
   folder, write a minimal `project.godot` (Compatibility renderer, no autoloads, no shader globals),
   unpack the Addon_Zip into it and SHALL delete the folder at the end, including when a step fails.
2. THE script SHALL run `Godot_Binary --headless --path <temp> --import` and require exit code 0 and no
   `SCRIPT ERROR` or `Parse Error` line.
3. THE script SHALL run `tools/addon_smoke/smoke_check.gd`, which calls `PS1Globals.register_missing()`,
   saves the project settings, then in a second Godot run instances `PS1Viewport`, creates a `PS1Settings`,
   calls `apply_to`, and loads each addon scene and shader resource, and SHALL require the line `SMOKE_OK`.
4. WHERE the `-Windowed` switch is given, THE script SHALL also run the temp project for 60 frames with the
   OpenGL 3 (Compatibility) driver and SHALL fail when the output contains `SHADER ERROR`,
   `Shader global` or `does not exist`.
5. THE script SHALL print that a headless pass cannot compile shaders, so only the `-Windowed` pass proves
   that the shaders compile with the registered globals.
6. THE script SHALL use only the Godot_Binary, the Addon_Zip and the temp folder, and SHALL NOT use the
   network or modify any file outside the temp folder and `build/`.

### Requirement 17: Demo scene decision

**User Story:** As an indie developer, I want to see the addon working in one click, so that I trust it
before I wire it into my game.

#### Acceptance Criteria

1. THE Addon SHALL keep its existing `demo/` folder (the test cube scene and the post-process demo scene)
   and SHALL NOT gain a new demo scene in this spec.
2. THE README SHALL name the two demo scenes, their keys 1 to 6, and say that the web build of the Game
   excludes `demo/`.
3. THE Empty_Project_Smoke SHALL load both demo scenes in the temp project.
4. THE Boundary_Test SHALL cover the `demo/` folder.

### Requirement 18: Root README and credits

**User Story:** As a judge opening the repository, I want a README that says what this is, where to play
and who made what, so that I can judge it fast.

#### Acceptance Criteria

1. THE root `README.md` SHALL be created with: the pitch line, a Play link placeholder
   (`PLAY_LINK_PLACEHOLDER`) that the User replaces after upload, what each deliverable is, how to build
   (`tools/export_web.ps1`, the export templates, `tools/publish_web.ps1`), how to run the tests, the addon install pointer, the roadmap
   as "what comes next" only, and the credits.
2. THE credits section SHALL state: textures from Screaming Brain Studios (CC0, Tiny Texture Pack 2),
   audio sources and authors as listed in `game/lost_souls/audio/CREDITS.md`, gdUnit4 6.2.3 by Mike Schulze
   (MIT), the Godot MCP server `@coding-solo/godot-mcp` pinned at 0.1.1 as a development tool, and Claude's
   supporting role as recorded in `docs/kiro-usage.md`.
3. THE root README SHALL state that the repository was created during the hackathon and that the first
   commit brought in work begun earlier in the hackathon, as required by `hackathon.md`, and SHALL NOT claim a web build is live until the User has
   uploaded it.
4. THE `test_credits_coverage.gd` test SHALL fail when an `.ogg` file under `game/lost_souls/audio/` or a
   `.png` file under `game/lost_souls/textures/` is not named in the `CREDITS.md` of its folder.
5. THE Agent SHALL NOT add the Play link, a live-build claim, a video link or a social link before the User
   supplies them.

### Requirement 19: Documentation and honesty rules

**User Story:** As the project owner, I want the logs to say what was and was not verified, so that I do not
submit a claim I cannot back.

#### Acceptance Criteria

1. WHEN this spec's work ends a session, THE Agent SHALL append a session entry to `docs/progress.md` that
   lists what was built, the measured sizes, the test count, and a `Not verified` list.
2. THE `Not verified` list SHALL include the web build in Chrome and Firefox, pointer lock, Tab focus, audio
   start after the first click, 3D panning in the browser, the 60 fps target, the shader compile in a
   browser, the Play link, and the empty-project windowed pass if it was not run.
3. THE Agent SHALL add a `docs/kiro-usage.md` entry for this spec, naming Kiro as the builder and Claude only
   where Claude contributed code.
4. THE Agent SHALL mark these as open User items until the User reports them done: the `gh-pages` push, the
   Pages setting, the repository visibility, the browser checklist and the release tag push.
5. THE `docs/progress.md` entry SHALL close the existing items "web build not verified: no export preset"
   only to the extent they are true: the preset exists, the verification stays open.

### Requirement 20: Submission checklist coverage and scope

**User Story:** As the project owner, I want to know which hackathon items this spec covers and which are
mine, so that nothing is forgotten.

#### Acceptance Criteria

1. THE Web_Doc SHALL hold a table of the `hackathon.md` items with an owner for each: repo public and MIT
   licence visible (User, Agent prepares the licence file), `.kiro/` committed and not in `.gitignore`
   (Agent checks), web build live and linked (User uploads, Agent prepares the build and the README
   placeholder), and video, write-up, third-party disclosure, pre-hackathon note, social post and blog post.
2. THE Web_Doc SHALL mark the video, the social post and the blog post as out of scope for this spec and as
   the User's, with a pointer to `.kiro/steering/hackathon.md`.
3. WHEN the final checkpoint runs, THE Agent SHALL run `git check-ignore .kiro` and
   `git ls-files .kiro | Select-Object -First 1` and report that `.kiro/` is tracked and not ignored.
4. THE Godot Asset Library submission SHALL be out of scope; THE Web_Doc SHALL note that the Addon_Zip
   layout and `LICENSE` are compatible with it.

### Requirement 21: Constraints and verification

**User Story:** As the project owner, I want this work to follow the steering rules and keep the suite green,
so that the release does not break the game.

#### Acceptance Criteria

1. THE Game SHALL contain no analytics, no network call and no load of a `user://` file after this spec,
   and the `test_web_safety_scan.gd` test SHALL fail when `game/lost_souls/` scripts or the addon contain
   `user://`, `HTTPRequest`, `HTTPClient`, `WebSocketPeer`, `StreamPeerTCP`, `PacketPeer`,
   `ENetMultiplayerPeer`, `JavaScriptBridge` or `OS.shell_open`.
2. THE Release_Scripts SHALL pin no third-party download, SHALL download nothing, and SHALL print every
   external version they depend on (Godot, PowerShell).
3. THE Agent SHALL keep every new GDScript function under 40 lines, with static typing on every variable and
   function, and SHALL prefix private members with an underscore.
4. THE `.kiro/settings/mcp.json` file SHALL keep empty `autoApprove` lists, and THE Agent SHALL NOT edit it.
5. WHEN the final checkpoint runs, THE full gdUnit4 suite SHALL pass with the Baseline_Suite plus the new
   tests, with 0 failures and 0 orphans.
6. THE Agent SHALL work on `feature/web-export-and-addon-release`, created from the current `main`, SHALL
   commit in small focused commits, SHALL NOT push or open a pull request without the User's request (Requirement 25 records the User's one authorisation to push the feature branch and `gh-pages`), and
   SHALL touch no other branch except the local `gh-pages` branch that the Publish_Script maintains.
7. THE file `.kiro/steering/structure.md` SHALL list the `tools/` folder with the single line
   `tools/                      PowerShell scripts: web export, publish to gh-pages, addon zip`, and the
   Agent SHALL make no other edit to that file.

### Requirement 22: Publish the web export to the gh-pages branch

**User Story:** As the project owner, I want the web export on its own `gh-pages` branch, so that GitHub
Pages can serve it while `main` never holds build output.

#### Acceptance Criteria

1. WHEN `tools/publish_web.ps1` runs, THE Publish_Script SHALL read the source folder (default `build/web`),
   copy only the Export_Set into the Gh_Pages_Branch, and write `.nojekyll`.
2. IF the source folder holds a file outside the Export_Set, a sub-folder, or lacks any of `index.html`,
   `index.js`, `index.wasm` and `index.pck`, THEN THE Publish_Script SHALL exit with code 10, list the
   offending names, and change nothing in git.
3. WHERE the `-DryRun` switch is given, THE Publish_Script SHALL print the file listing with sizes, the
   target branch state and the planned commit message, SHALL change nothing in git or on disk, and SHALL
   apply the same check as criterion 2 (exit code 10 on a violation).
4. THE Publish_Script SHALL do every git write inside a temporary git worktree created under the operating
   system temp folder, and SHALL remove the worktree and its folder at the end, including after a failure.
5. WHILE the Publish_Script runs, THE current working tree, index and checked-out branch SHALL stay
   unchanged, and THE script SHALL compare `HEAD` and `git status --porcelain` before and after and exit
   with code 12 if they differ.
6. IF the local branch `gh-pages` does not exist, THEN THE Publish_Script SHALL create it as an orphan
   branch with no history from `main`. Otherwise THE script SHALL add one commit on top of it.
7. THE Publish_Script SHALL write the commit message `Publish web build from <short hash>`, where the hash is
   the current `HEAD` of the source tree, with the suffix `-dirty` when the working tree has uncommitted
   changes.
8. IF the new tree equals the tree of the branch tip, THEN THE Publish_Script SHALL report "up to date" and
   SHALL NOT create an empty commit.
9. THE Publish_Script SHALL NOT push unless the `-Push` switch is given, SHALL push only the `gh-pages`
   branch, and SHALL NEVER force-push. The push of `gh-pages` and the enabling of Pages in the repository
   settings SHALL remain User decisions, except for the one push that Requirement 25 authorises.
10. THE `build/` folder SHALL stay ignored on `main` and on every feature branch, and
    `git ls-tree -r --name-only gh-pages` SHALL list only Export_Set names.
11. THE Agent SHALL verify criteria 2 and 3 with a `-DryRun` run on the real `build/web` (expect exit 0 and
    a listing of Export_Set files only) and with a `-DryRun -SourceDir` run on a temporary folder that holds
    a stray file (expect exit 10).

### Requirement 23: Release tag

**User Story:** As the project owner, I want the `v1.0.0` tag created only after I have confirmed the web
build in a browser, so that the tag never marks an unverified build.

#### Acceptance Criteria

1. WHILE the User has not reported that the Browser_Checklist passed, THE Agent SHALL NOT create the tag
   `v1.0.0`.
2. WHEN the User reports that the Browser_Checklist passed and the system date is 2 December, THE Agent
   SHALL create the local annotated tag `v1.0.0` on the commit the User names, after it has checked that
   `plugin.cfg` reads `version="1.0.0"` and that the commit exists.
3. IF the system date is not 2 December when the User reports the checklist passed, THEN THE Agent SHALL
   report the date and SHALL NOT create the tag.
4. THE Agent SHALL NOT push the tag. Pushing the tag SHALL remain a User decision.

### Requirement 24: Main scene set and loadable

**User Story:** As a judge, I want the published page to start the game, so that I see the first corridor and
not an engine error screen.

The tests, the exports and the HTTP checks of this spec never started the project, so none of them could see a
missing main scene. This requirement adds the setting and two guards.

#### Acceptance Criteria

1. THE `game/project.godot` file SHALL set `run/main_scene="res://lost_souls/level/day1_scene.tscn"` under
   `[application]`.
2. WHEN the line of criterion 1 is added, THE `game/project.godot` diff SHALL consist of that one added line
   and no other change.
3. THE Main_Scene file SHALL exist, and WHEN a headless run loads and instantiates it, THE instantiation SHALL
   return a non-null node that the test then frees.
4. THE `test_main_scene.gd` test SHALL parse `res://project.godot` and fail when `run/main_scene` is absent
   from `[application]`, when its value differs from the value of criterion 1, when the file does not exist,
   or when the scene does not load and instantiate.
5. IF `run/main_scene` is absent from `[application]` of the project file, or names a file that does not
   exist, THEN THE `export_web.ps1` script SHALL exit with code 8 before it empties `build/web/` and before it
   starts an import or an export, and SHALL print a message that names the key `run/main_scene`, the project
   file and (when a path is set) the missing path.
6. THE `export_web.ps1` script SHALL accept a `-ProjectFile` parameter (default `game/project.godot`), so that
   the exit-8 path can be tested against a temporary copy without editing the repository.

### Requirement 25: Republish after the blocker fix

**User Story:** As a judge, I want the live page replaced by a build that starts, so that the Play link works.

The User authorised pushing both the feature branch and `gh-pages` in this change. For that push this
requirement takes precedence over Requirements 21.6 and 22.9 and Resolved Decision 3. Force-pushing stays
forbidden. Enabling Pages, the browser checks, the repository visibility and the tag stay with the User.

#### Acceptance Criteria

1. WHEN the main scene fix is committed, THE `export_web.ps1` script SHALL exit 0 on the re-export, the pack
   scan SHALL find no forbidden fragment, every Size_Budget number SHALL hold, and `build/web/` SHALL hold the
   same 10 file names that task 2.3 recorded at the first export.
2. WHEN the re-export passes, THE Agent SHALL repeat the local HTTP check of Requirement 4.3 on the new build.
3. WHEN `git status --porcelain` prints nothing and the fix is committed, THE Publish_Script SHALL add one
   commit on top of the existing `gh-pages` tip, with the message `Publish web build from <new short hash>`
   and without the `-dirty` suffix, so that `gh-pages` holds two commits.
4. WHEN the Agent pushes `gh-pages`, THE Agent SHALL first run `git fetch origin`.
5. IF `origin` has no `gh-pages` after the fetch, THEN THE Agent SHALL push with `git push origin gh-pages`.
6. IF `origin/gh-pages` exists and is an ancestor of the local `gh-pages`, THEN THE Agent SHALL push with
   `git push origin gh-pages` as a fast-forward.
7. IF `origin/gh-pages` exists and is not an ancestor of the local `gh-pages`, THEN THE Agent SHALL stop,
   report both tips and wait for the User.
8. THE Agent SHALL NOT use `--force`, `--force-with-lease` or a refspec that starts with `+` in any push.
9. WHEN the full suite passes, THE Agent SHALL push `feature/web-export-and-addon-release` to `origin` as a
   normal fast-forward and SHALL NOT open a pull request.
10. THE Web_Doc SHALL record Claude's partial check with the label "Chromium-based in-app browser, local
    server": loads, renders, Tab panel opens and key toggle work are recorded as OK; pointer lock and audio
    are recorded as NOT VERIFIED; every other cell stays NOT VERIFIED until the User reports it.
11. THE Web_Doc Browser_Checklist SHALL start with the row "Page starts: the first corridor appears and no
    'Can't run project: no main scene defined' screen is shown" and SHALL hold a row "First click captures the
    mouse (pointer lock); the console may show one pointer-lock error before the first click, which is the
    startup capture attempt", each for Chrome and for Firefox, each cell NOT VERIFIED.
12. THE `docs/progress.md` file SHALL record the blocker, the fix, and that the first `gh-pages` commit (source
    `030f268`) could not start the game.

## Out of Scope

- Days 2 to 7, the seabed map, more creatures (roadmap only).
- Any new game feature, scene, asset or look change. Fallbacks in Requirement 10 need the User's approval.
- Installing export templates, addons or MCP servers (the Agent never does this).
- Running a browser, pushing `gh-pages`, uploading to itch.io, making the repository public, enabling Pages
  in the repository settings, pushing a tag (User actions).
- The itch.io upload itself: optional, only if time allows after Pages works, and not a task in this plan.
- The video, the social post and the blog post (User; see `hackathon.md`).
- A GitHub Actions workflow (it would download templates in CI, which this project has not approved).
- Godot Asset Library submission.
- Mobile browsers and touch input. A shader-precision risk on mobile GPUs is recorded, not tested.
- Encryption of the pack, PWA support, an offline mode.

## Resolved Decisions

1. **Commit `game/export_presets.cfg`.** The Web preset holds no credentials (no keys, no tokens), and a
   committed preset makes the build reproducible from a clean clone, which the submission benefits from.
   `.gitignore` loses its `export_presets.cfg` line. A test (Requirement 1.7) guards against a secret or a
   drift in the options.
2. **Export path `../build/web/index.html`.** `build/` is already ignored. `index.html` is the file name
   because GitHub Pages and itch.io both look for it at the root, and Godot names its other files after it.
3. **Build output is not on `main` (User decision).** The web export is published to a separate orphan
   `gh-pages` branch that holds only the exported files, through `tools/publish_web.ps1` (Requirement 22).
   `build/` stays ignored on `main` and on feature branches. The Agent may create and commit the local
   `gh-pages` branch; enabling Pages is the User's, and the one push of `gh-pages` that Requirement 25 authorises is the only push the Agent makes.
4. **Host: GitHub Pages primary (User decision).** Pages serves the game as a top-level page, so pointer
   lock is not blocked by an iframe `allow` policy, and the URL is stable. itch.io is optional and only if
   time allows after Pages works; it is described in the Web_Doc and the notes, not queued as a task.
5. **Size numbers 50 MB total, 8 MB pck, about 15 MB zip.** The engine `index.wasm` dominates and is outside
   our control (39.5 MB in the User's test export); the game assets are about 0.6 MB. The total and pck
   numbers stay as approved. The zip number is derived from the wasm on the assumption that it compresses
   well and is to be measured at the first export, not assumed; the original 25 MB ceiling is dropped in
   favour of 15 MB, and the User decides if the measurement is higher.
6. **Exclude `demo/` and `*.md` from the web pack, not from the addon zip.** The game does not use the demo
   scenes, and the addon needs them.
7. **Keep the existing demo folder; add no new demo scene.** It is already small (about 12 KB) and shows the
   toggles. A second demo would be new scope.
8. **Scripts live in a new root folder `tools/`, committed as small `.ps1` files.** They are repository
   tooling, not game code, so they must not sit inside `game/` where Godot would import them and the export
   would have to exclude them. The User approved one line for `tools/` in `.kiro/steering/structure.md`
   (Requirement 21.7); that edit is made.
9. **The Addon_Zip is built by script and not committed.** The script is the source of truth, and a zip in
   git would go stale with every addon edit.
10. **The plugin registers the shader globals.** Without them the addon is not drop-in. `plugin.gd` writes
    the missing entries on enable. The README keeps the manual block as a fallback.
11. **The boundary check is a gdUnit4 test.** It runs with the normal suite, and `package_addon.ps1` checks
    the zip entry list on its own. The smoke project is the stronger proof: a reference to game code fails to
    load there.
12. **Canvas stretch mode stays disabled for the first web build (User decision).** The held fallback is
    `canvas_items` with aspect `keep`, applied only if the browser shows a wrong-size HUD or panel and the
    User approves (Requirement 6.6).
13. **`.nojekyll` is written to `build/web/`, not the zip.** It stops GitHub Pages from running Jekyll over
    the files, and itch.io has no use for it.
14. **No new autoload and no game-code change** for the web build. Any fix the browser check calls for is a
    named fallback that waits for the User's approval.
15. **Copyright holder is `aq1608`, with no email address (User decision).** It is used in both `LICENSE`
    files, the `plugin.cfg` author, the README and the CHANGELOG. `package_addon.ps1` fails on `<YOUR NAME>`
    or an email address, so the placeholder switch is gone.
16. **Release tag `v1.0.0` (User decision).** Created locally on 2 December and only after the User reports
    that the browser checklist passed. The push is the User's (Requirement 23).
17. **Template check is a safety, not a gate.** The templates are installed. The script keeps exit code 2 and
    a `-TemplateRoot` parameter so the path can be tested without touching them.

All six earlier open questions (copyright holder, host, build output, stretch mode, `structure.md`, release
tag) are answered by decisions 3, 4, 12, 15, 16 and the `structure.md` note in decision 8.

## Risks

1. **Pointer lock inside an iframe (itch.io, optional).** An iframe without the right `allow` attributes can
   refuse pointer lock, and fullscreen may be needed. Mitigation: Pages is the primary link; the itch.io
   fullscreen button and a checklist row apply only if the optional itch.io page is made.
2. **Tab focus.** The browser may move focus off the canvas on Tab, and the panel's `set_input_as_handled`
   does not stop the browser. Mitigation: a manual check and the approved-only `head_include` fallback.
3. **Audio autoplay.** The browser starts the audio context only after a gesture; the ambience may be silent
   until the first click. 3D panning under Sample playback in a browser is untested. Mitigation: checklist
   rows, and the two fallbacks in Requirement 7.6.
4. **Re-capture delay.** Some browsers refuse a new pointer lock for about a second after Esc. Closing the
   panel needs a click, and an immediate click may fail once. Mitigation: record in the checklist; no code
   change.
5. **File size.** The engine wasm is large and the first load is slow on a poor connection. Mitigation: the
   budget numbers, gzip on both hosts, and measurement.
6. **Shader precision on mobile GPUs.** The vertex snap multiplies clip coordinates by half the snap
   resolution; a device that runs fragment shaders at medium precision could show different jitter. Mobile
   is out of scope; the risk is recorded.
7. **Single-thread audio latency.** The no-threads template mixes audio on the main thread, so a frame spike
   can cause crackle or late footsteps. Mitigation: a listening row in the checklist.
8. **Dummy renderer in headless runs.** A passing headless export or test run says nothing about shader
   compilation. Mitigation: the `-Windowed` smoke pass and the browser checklist.
9. **Drop-in globals through `ProjectSettings`.** A running editor may need a restart to pick up new globals.
   Mitigation: also register them with `RenderingServer` at enable time, and keep the manual block in the
   README; the windowed smoke pass tests the result.
10. **Template mismatch.** Templates for another 4.x version will not export. Mitigation: the version check
    in Requirement 2.5 and the template check in Requirement 2.1.
11. **Wrong files on `gh-pages`.** A careless publish could put source, documents or a stray file on a public
    branch. Mitigation: the Export_Set check with exit code 10, the `-DryRun` listing, the temporary
    worktree, and a `git ls-tree` check of the branch (Requirement 22).
12. **Working tree disturbed by the publish.** Branch switching in the main checkout could lose work.
    Mitigation: the script never checks out another branch in the main checkout; HEAD and `git status` are
    compared before and after (exit code 12).
13. **Wasm in `gh-pages` history.** Every publish with a changed `index.wasm` adds about 40 MB (uncompressed)
    to the repository history, and GitHub warns on files over 50 MB and rejects files over 100 MB. The
    current wasm is below the warning size. Mitigation: publish deliberately, not on every change; the
    User may later squash `gh-pages` by deleting and re-creating it, which is outside this spec.
14. **Zip budget is a guess until measured.** The 15 MB zip number assumes the wasm compresses well.
    Mitigation: the first export measures it and the Agent reports the real number (Requirement 5.2).
15. **Stretch fallback changes the look.** Switching to `canvas_items` would change the desktop HUD. It is
    held, not applied (Requirement 6.6).

## Requirements-to-Verification Map

| Requirement | Verification | Run by |
|---|---|---|
| 1.1 to 1.5, 1.7 | `test_web_export_config.gd` (gdUnit4, example) | Agent |
| 1.6 | `git check-ignore game/export_presets.cfg` prints nothing; `git check-ignore build/web` prints a match | Agent |
| 2.1 to 2.5 | Run `export_web.ps1 -TemplateRoot <empty temp folder>`: expect exit 2 and the instructions; run it with no Godot path: expect exit 1 | Agent |
| 2.6 | Review of the diff: no template, addon or MCP change | Agent |
| 3.1 to 3.6 | `export_web.ps1` real run (templates installed) | Agent |
| 3.7 | The `-TemplateRoot` negative run above | Agent |
| 4.1, 4.2 | Script run; list zip entries and check `index.html` has no folder prefix | Agent |
| 4.3 | Local HTTP check of headers | Agent |
| 4.4 | `git check-ignore build/web/index.html` prints the `build/` rule; `git ls-tree` of `main` has no `build/` | Agent |
| 4.5, 4.6 | Web_Doc review | Agent writes, User performs the push, Pages setting and any itch.io upload |
| 5.1 to 5.3 | The script's size table and pack scan | Agent |
| 5.4, 5.5, 5.6 | Report in `docs/progress.md`, compared with the User's test export | Agent |
| 6.1 | `test_web_export_config.gd` asserts no `display/window` keys were added | Agent |
| 6.6 | Web_Doc fallback text; diff shows no `display/window` change | Agent |
| 6.2, 6.3, 6.5 | Browser_Checklist | User |
| 7.1 to 7.4 | Browser_Checklist | User |
| 7.5 to 7.7 | Fallback applied only after approval; diff review | Agent, User |
| 8.1 to 8.3, 8.6 | Web_Doc table | Agent |
| 8.4, 8.5 | Browser_Checklist | User |
| 9.1 to 9.6 | Web_Doc content; results from the browser | Agent writes, User runs |
| 10.1 to 10.4 | Web_Doc content; no unapproved change in the diff | Agent |
| 11.1 to 11.4 | `plugin.cfg`, `LICENSE`, `CHANGELOG.md` review; `test_addon_release_files.gd` (holder `aq1608`, no placeholder, no email) | Agent |
| 11.5, 11.6 | `package_addon.ps1` run (expect 0) and a negative run on a temp copy holding `<YOUR NAME>` or an email (expect exit 7) | Agent |
| 12.1, 12.2, 12.7 | `test_ps1_globals.gd` (parity, missing-list property) | Agent |
| 12.3 to 12.5 | `addon_smoke.ps1` registration step; editor enable by the User | Agent, User |
| 12.6 | README review | Agent |
| 13.1 to 13.8 | `test_addon_release_files.gd` (section order, field names, no mojibake) | Agent |
| 14.1 to 14.4, 17.4 | `test_addon_boundary.gd` | Agent |
| 15.1 to 15.6 | `package_addon.ps1` run and zip entry list | Agent |
| 16.1 to 16.3, 16.5, 16.6, 17.3 | `addon_smoke.ps1` (headless) | Agent |
| 16.4 | `addon_smoke.ps1 -Windowed` | Agent (needs a GPU session; else User) |
| 17.1, 17.2 | Folder listing and README review | Agent |
| 18.1 to 18.3, 18.5 | README review | Agent |
| 18.4 | `test_credits_coverage.gd` | Agent |
| 19.1 to 19.5 | Docs review | Agent |
| 20.1, 20.2, 20.4 | Web_Doc table | Agent |
| 20.3 | The two git commands | Agent |
| 21.1 | `test_web_safety_scan.gd` | Agent |
| 21.2 to 21.4, 21.6 | Diff review | Agent |
| 21.5 | Full headless gdUnit4 run | Agent |
| 21.7 | `git diff main -- .kiro/steering/structure.md` shows exactly one added line | Agent |
| 22.1, 22.2, 22.3, 22.11 | `publish_web.ps1 -DryRun` on `build/web` (exit 0, Export_Set listing only) and on a temp folder with a stray file (exit 10) | Agent |
| 22.4 to 22.8 | Local `publish_web.ps1` run, then `git worktree list`, `git status`, `git rev-parse HEAD` unchanged; a second run reports "up to date" | Agent |
| 22.9 | No `-Push` in any Agent run; `git branch -r` shows no new `origin/gh-pages` from the Agent | Agent |
| 22.10 | `git ls-tree -r --name-only gh-pages` lists only Export_Set names; `git check-ignore build/web/index.html` prints a match | Agent |
| 23.1 to 23.4 | `git tag -l v1.0.0` is empty until the User reports the checklist passed on 2 December; tag is not pushed | Agent, User |
| 24.1, 24.2 | `git diff` of `game/project.godot` shows exactly one added line, and `test_main_scene.gd` | Agent |
| 24.3, 24.4 | `test_main_scene.gd` (parse, equality, file exists, load, instantiate, free) | Agent |
| 24.5, 24.6 | `export_web.ps1 -ProjectFile <temp copy without the line>` and `<temp copy with a missing path>`: expect exit 8 each time | Agent |
| 25.1, 25.2 | Re-run `export_web.ps1` (exit 0, pack scan, budgets, 10 names), then the local HTTP check | Agent |
| 25.3 | `publish_web.ps1` from a clean tree; `git log gh-pages` shows two commits and the new hash | Agent |
| 25.4 to 25.9 | `git fetch origin`, `git merge-base --is-ancestor`, then the two normal pushes; `git ls-remote` shows both tips; no force flag in the command history | Agent |
| 25.10 to 25.12 | Review of `docs/web-build.md` and `docs/progress.md` | Agent writes, User supplies browser results |