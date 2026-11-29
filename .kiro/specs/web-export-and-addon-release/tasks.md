# Implementation Plan: web-export-and-addon-release

## Overview

This plan builds two releasable things without touching the game: a single-threaded web export of
*Atlantis: Lost Souls* (preset, script, size and pack checks, zip, documentation, a browser checklist for
the User) and a drop-in release of the `ps1_resurrect` addon (version 1.0.0, licence, changelog, README, the
`PS1Globals` registration, boundary test, packaging script, empty-project smoke test). It also creates the
root `README.md` and checks the credits.

**Implementation language: GDScript for the addon script and the tests, PowerShell 5.1-compatible for the
`tools/` scripts** (the design gives concrete code for both, so no language question is needed).

**Branch:** `feature/web-export-and-addon-release`, stacked on `feature/quirk-toggle-menu` (commit
`6d1853b`, so the Tab panel exists). Do not merge or rebase. Do not push or open a pull request unless the
User asks.

**What the Agent does and what the User does.**
- Agent: files, tests, headless imports and exports, local zips, local scripts, a local HTTP check.
- User only: install the 4.7.2 export templates (task 4, a gate), run the web build in Chrome and Firefox
  (task 9), upload to GitHub Pages or itch.io, make the repository public, enable Pages, supply the
  copyright holder name. The Agent never reports one of these as done.

**Gates and what happens when they are closed.**
- *Template gate (task 4).* The templates folder is empty today. If it is still empty when the Agent reaches
  task 5, the Agent skips tasks 5.1 and 5.2, writes "web export not run: templates missing" in the progress
  entry, and continues with tasks 6 to 8. The final checkpoint then reports the web export as NOT RUN.
- *Copyright holder (task 6.4).* If the User does not answer, the placeholder stays and the Agent builds the
  addon zip with `-AllowPlaceholder`, labelling the zip a draft in the report.
- *Windowed smoke pass (task 6.9).* If no GPU session is available the Agent records "windowed pass not run"
  and the item stays on the Not verified list.

**No game code changes.** No task edits a file under `game/lost_souls/` or `game/addons/gdUnit4/`. The only
`game/` files added are `game/export_presets.cfg`, the new addon files and the new tests. A game change
happens only if the User approves a named fallback from the Web_Doc, and that is a separate change request.

Order, following the design:
1. Repository hygiene, the Web preset and its two guard tests.
2. The export script, its negative run (templates absent), and `docs/web-build.md`.
3. Checkpoint, then the template gate (a User task).
4. The real export and a local HTTP check (after the gate).
5. The addon: globals registration, tests, release files, README, packaging, smoke test.
6. Root README and credits coverage.
7. Docs, the User's browser checklist, final checkpoint.

Design points every task must honor:
- **Single-threaded only.** `variant/thread_support=false` and `variant/extensions_support=false`. No
  header, no `SharedArrayBuffer`, no `head_include` unless the User approves the Tab fallback.
- **Nothing is installed or downloaded.** No export template, addon or MCP server. Scripts download nothing.
- **Nothing is claimed that was not run.** Browser results, pointer lock, Tab focus, audio start, 3D panning,
  60 fps, shader compile in a browser, the Play link and the windowed smoke pass stay NOT VERIFIED until the
  User reports them.
- **Headless proves little about shaders.** A headless export or test cannot compile shaders (dummy
  renderer). Say so wherever a headless result is reported.
- **Never invent the copyright holder or a checksum.**
- **The addon stays free of game code.** The Boundary_Test, the zip entry check and the smoke project guard it.
- Project code rules for every GDScript task: static typing on every variable, parameter and return value;
  explicit types for locals (Variant inference is a parse error under warnings-as-errors); functions under 40
  lines; private members start with an underscore; no `get_node` in `_process`; `class_name` first when other
  scripts use it.
- After adding a script or scene, run `--headless --import` twice so `.uid` files exist, and commit the
  `.uid` files with their scripts.
- Keep CRLF line endings in existing docs; edits must show only added or changed lines in the diff.

## Tasks

- [ ] 1. Repository hygiene and the Web preset
  - [ ] 1.1 Stop ignoring the export preset
    - In `.gitignore`, delete the line `export_presets.cfg` and keep `build/`. Keep every other line and the
      line ending style. Do not add `docs/` or `build/` exceptions.
    - Verify: `git check-ignore -v game/export_presets.cfg` prints nothing, and
      `git check-ignore -v build/web/index.html` still prints the `build/` rule.
    - _Requirements: 1.6_

  - [ ] 1.2 Write `game/export_presets.cfg`
    - Create the file with the `Web` preset from the design (`[preset.0]` and `[preset.0.options]`).
    - Before writing, fetch the Godot export documentation for the web platform and check each option name
      (`variant/thread_support`, `variant/extensions_support`, `html/canvas_resize_policy`,
      `html/focus_canvas_on_start`, `progressive_web_app/enabled`, `script_export_mode`, the encryption keys).
      Keep only options that exist in 4.x; if an option name differs, use the documented name and note the
      difference in a comment-free way in the task report (the cfg format has no comments).
    - Leave `custom_template/*`, `html/custom_html_shell`, `html/head_include` and the encryption filters empty.
    - Do not run an export in this task. Check the file loads: `godot --headless --path game --quit-after 1`
      shows no export-preset error.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

  - [ ] 1.3 Write `game/tests/test_web_export_config.gd`
    - `export_presets.cfg` sits in the project root, so read it with
      `FileAccess.open("res://export_presets.cfg", FileAccess.READ)` (or the globalized path if `res://`
      refuses the file) and pass the text to `ConfigFile.parse`. Parse `res://project.godot` with `ConfigFile.load`.
    - Assert every row of the "Preset keys the test asserts" table in the design, that `exclude_filter` holds
      the five patterns, that no encryption key key exists, that `rendering/renderer/rendering_method` is
      `gl_compatibility`, that the `autoload` section has exactly `GameState` and `AudioManager`, and that
      `project.godot` has no `display/window/*` entries (Requirement 6.1).
    - One assertion per behaviour, each with a message that names the key, so a drift is easy to read.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.7, 6.1_

  - [ ] 1.4 Write `game/tests/test_web_safety_scan.gd`
    - Recursively read every `.gd` file under `res://lost_souls/` and `res://addons/ps1_resurrect/` (skip
      comment-only lines that start with `##` or `#`) and fail when a line contains `user://`,
      `HTTPRequest`, `HTTPClient`, `WebSocketPeer`, `StreamPeerTCP`, `PacketPeer`, `ENetMultiplayerPeer`,
      `JavaScriptBridge` or `OS.shell_open`. Report file and line.
    - Add a self-test on an in-memory string that proves the matcher catches one token and accepts clean text.
    - Today's search found no match, so the test must pass on the current tree; if it does not, report the
      match and stop.
    - _Requirements: 21.1_

- [ ] 2. Export script, negative run and the web document
  - [ ] 2.1 Write `tools/export_web.ps1`
    - Implement the nine steps and exit codes of the design (Resolve-Godot, Test-Templates, Clear-WebOutput,
      Invoke-Godot, Test-Output, Test-PackContents, Measure-Budget, New-ItchZip, `.nojekyll`).
    - Parameters: `-Godot`, `-SkipZip`. Fall back to `$env:GODOT_PATH`. No hard-coded user path.
    - The version check requires the `--version` output to start with `4.7.2.stable`.
    - The zip is written with `System.IO.Compression.ZipFile` and forward-slash entry names; `.nojekyll` is
      not in the zip. Delete only inside `build/web` after resolving and checking the path.
    - The script downloads nothing and prints the PowerShell and Godot versions it used.
    - Must run on Windows PowerShell 5.1 (no `??`, no ternary, no `-AsHashtable`).
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 4.1, 4.2, 5.2, 5.3, 21.2_

  - [ ] 2.2 Run the script with the templates absent
    - Run `tools/export_web.ps1 -Godot <path from the User's GODOT_PATH or .kiro/settings/mcp.json env>`.
      Expect exit code 2 and the gate text, with the version folders found (none today) and no file written
      under `build/web/`.
    - Also run it with no `-Godot` and no `GODOT_PATH`: expect exit 1 and the message.
    - If templates are present (the User already installed them), this task becomes a normal run: skip to
      task 5.1 and note it.
    - Record both outputs in the task report. Do not write progress.md here (task 8.1 does).
    - _Requirements: 2.1, 2.4, 2.5, 3.5_

  - [ ] 2.3 Write `docs/web-build.md`
    - Sections: Status (all browser results NOT VERIFIED); Template gate (menu path, file name
      `Godot_v4.7.2-stable_export_templates.tpz`, target folder, expected `web_nothreads_release.zip`, the
      `SHA512-SUMS.txt` checksum note, what to do if missing, and a statement that the Agent does not
      install them); Build (`tools/export_web.ps1` command, outputs, budget numbers); Hosting (GitHub Pages
      steps from a `gh-pages` branch, itch.io steps with viewport 1152 x 648, fullscreen button, the
      SharedArrayBuffer option off; both marked User actions); Local test (`python -m http.server 8080
      --directory build/web`, `http://localhost:8080/`); Canvas and window facts (Requirement 6.4); Shader
      review table (the nine rows of the design, status `Reviewed by reading`, the headless caveat);
      Browser checklist and results table (every item of Requirement 9.2 for Chrome and Firefox, every cell
      `NOT VERIFIED`); Tab and audio fallbacks (Requirements 7.5 and 7.6, marked "needs your approval");
      Performance fallback list (the six items of Requirement 10.1, in order, each with its look impact);
      Submission checklist table (Requirement 20.1 and 20.2, with owner); Asset Library note; Risks (the ten
      of the requirements).
    - Review the five shader files by reading them before filling the table; list any feature that is not in
      the design table.
    - Do not write any checksum value. Do not mark any browser cell as passed.
    - _Requirements: 2.2, 2.3, 4.4, 4.5, 4.6, 6.4, 6.5, 7.5, 7.6, 8.1, 8.2, 8.3, 8.4, 8.6, 9.1, 9.2, 9.3, 9.4, 9.5, 10.1, 10.2, 10.3, 10.4, 20.1, 20.2, 20.4_

- [ ] 3. Checkpoint - Ensure all tests pass
  - Run the full headless gdUnit4 suite (`addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`
    from `game/`) after the first five waves of the graph (through task 6.9). Expect the 315 baseline tests
    plus the new ones, 0 failures, 0 orphans. Delete `game/reports/` and any log afterwards.
  - Ask the User if questions arise.

- [ ] 4. USER GATE: install the Godot 4.7.2 web export templates (human task, not executed by the Agent)
  - The User opens the Godot 4.7.2 editor, chooses `Editor > Manage Export Templates`, and installs the
    templates with `Download and Install` (or `Install From File` with
    `Godot_v4.7.2-stable_export_templates.tpz`), then checks the download against `SHA512-SUMS.txt` from the
    release page.
  - The User confirms `%APPDATA%\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip` exists.
  - The User opens `Project > Export`, selects `Web`, and confirms that `Thread Support` is off and the export
    path is `../build/web/index.html`. If an option looks different from the preset, the User tells the Agent.
  - This task is not in the dependency graph. The Agent never installs templates.

- [ ] 5. Real web export (runs only after task 4)
  - [ ] 5.1 Run the export and the checks
    - Run `tools/export_web.ps1`. Expect exit 0, the four required files, a clean pack scan, the size table
      and the Itch_Zip.
    - Open the zip entry list and confirm `index.html` has no folder prefix and no entry has a backslash.
    - Compare the sizes with the Size_Budget. If a number is over, report the three largest files and stop for
      the User; do not shrink assets.
    - Keep the full table for task 8.1. Do not commit `build/`.
    - Say in the report that the export ran headless and proves nothing about shader compilation.
    - _Requirements: 3.1, 3.3, 3.4, 4.1, 4.2, 5.1, 5.2, 5.3, 5.4, 5.5_

  - [ ] 5.2 Check the build over a plain local server
    - Start `python -m http.server 8080 --directory build/web` as a background process, request
      `/index.html`, `/index.js`, `/index.wasm` and `/index.pck` with `Invoke-WebRequest`, and confirm each
      answers 200, the wasm file has content type `application/wasm`, and the response has no
      `Cross-Origin-Opener-Policy` or `Cross-Origin-Embedder-Policy` header. Then stop the server.
    - Report that this is an HTTP check only; the game was not run in a browser.
    - _Requirements: 9.1, 4.3_

- [ ] 6. Addon release
  - [ ] 6.1 Add `ps1_globals.gd` and update `plugin.gd`
    - Create `game/addons/ps1_resurrect/ps1_globals.gd` exactly as in the design (`DEFS`, `missing`,
      `server_type`, `register_missing`), statically typed, each function under 40 lines.
    - Replace `plugin.gd` with the `_enable_plugin` / `_disable_plugin` version of the design.
    - Run `--headless --import` twice and keep the `.uid` files. Do not touch `ps1_settings.gd`, `ps1_math.gd`
      or any shader.
    - Check `register_missing()` once in a throwaway project in the OS temp folder (no globals): it adds 12 and
      does not error. Delete the temp folder.
    - _Requirements: 12.1, 12.3, 12.4, 12.5, 12.7_

  - [ ] 6.2 Write `game/tests/test_ps1_globals.gd`
    - **Property 1: Missing globals are exactly the complement.** Fixed seed 42, 500 iterations, a fuzzer that
      builds a random subset of the 12 names plus random extra names. Tag with
      `Feature: web-export-and-addon-release, Property 1`.
    - **Property 2: Definitions match the project and the settings defaults.** Loop over `DEFS`, compare with
      the `[shader_globals]` section of `res://project.godot` (type and value, `is_equal_approx` for floats
      and vectors) and with a fresh `PS1Settings` (`snap_resolution`, `fog_*`, `quant_levels`,
      `dither_strength`, the booleans). Also assert the count is 12 on both sides. Tag with
      `Feature: web-export-and-addon-release, Property 2`.
    - Example test: `server_type` maps `bool`, `vec2`, `color`, `float` and an unknown string to the expected
      enums.
    - **Validates: Requirements 12.1, 12.2, 12.3, 12.4, 12.7**

  - [ ] 6.3 Write `game/tests/test_addon_boundary.gd`
    - A static `find_violations(text: String) -> Array` helper (line number and token) shared by the property
      and the scan. Whole-word matching for `GameState`, `AudioManager`, `Day1Scene`, `Player`, `Stalker`,
      `Flashlight`; substring matching for `res://lost_souls` and `res://tests`; any `res://` path that does
      not start with `res://addons/ps1_resurrect/` is a violation.
    - **Property 3: The boundary matcher flags every forbidden token with its line.** Fixed seed 42, 500
      iterations, random clean lines, one inserted token at a chosen line; also the `PlayerLike` and
      `GameStateful` non-matches. Tag with `Feature: web-export-and-addon-release, Property 3`.
    - Example test: read every `.gd`, `.tscn`, `.tres`, `.gdshader` and `.gdshaderinc` under the addon,
      including `demo/` and `nodes/`, and assert no violation, naming file and line when one exists.
    - If the current addon already has a violation (for example a demo scene path), report it and stop for the
      User; do not edit game code to hide it.
    - **Validates: Requirements 14.1, 14.2, 14.3, 14.4, 17.4**

  - [ ] 6.4 Update `plugin.cfg`, add `CHANGELOG.md` and `LICENSE`
    - `plugin.cfg`: `version="1.0.0"` and the new description of the design. Keep `script="plugin.gd"` and the
      author unless the User gives another.
    - `CHANGELOG.md`: Keep a Changelog form, one `[1.0.0] - <system date>` entry listing the eight quirks,
      `PS1Settings`, `PS1Viewport`, `PS1Math`, the globals registration and the demo scenes. Read the date
      from the system clock.
    - `LICENSE`: the MIT text identical to the root `LICENSE`.
    - **Question for the User first:** ask for the Copyright_Holder name with `user_input`. If given, replace
      `<YOUR NAME>` in both the root `LICENSE` and the addon `LICENSE` in the same commit, and note in the
      report that `docs/progress.md` must drop the open item (task 8.1). If not given, keep the placeholder in
      both and report it as open. Never invent a name.
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.5_

  - [ ] 6.5 Rewrite the addon `README.md`
    - Follow the section order of Requirement 13.1 and the quirk table of the design. Keep every statement
      that is still true in the current README (the three known limits, requirements, PS1Viewport usage, the
      new `PS1Settings` fields, the post notes) and fix the mojibake (`â€”`, `Ã©`): save as UTF-8 without a
      BOM.
    - Install steps: copy `addons/ps1_resurrect/`, enable the plugin (which registers the 12 globals), the
      Compatibility renderer, the manual `[shader_globals]` fallback block (copy it from `game/project.godot`,
      not from memory), and the note that disabling the plugin leaves the globals.
    - API: list the public members that exist in `ps1_settings.gd`, `nodes/ps1_viewport.gd`, `ps1_math.gd`
      and `ps1_globals.gd`; read the code, do not guess names.
    - Demo section: name the two demo scenes and their keys 1 to 6; say the game's web build excludes
      `demo/`.
    - Screenshot placeholder list (names, scene, state; no embedded images). Licence line and the known
      limit about z-buffer and polygon sorting.
    - _Requirements: 12.5, 12.6, 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 17.2_

  - [ ] 6.6 Write `game/tests/test_addon_release_files.gd`
    - Assert: `plugin.cfg` version is `1.0.0` and its script exists; `LICENSE` and `CHANGELOG.md` exist and the
      changelog has a `[1.0.0]` heading; the README contains the required section headings in the required
      order; every `PS1Settings` field named in the README quirks table is an actual property of
      `PS1Settings`; the README contains no `â€` and no `Ã` and no byte order mark.
    - Do not assert the copyright holder (the User may not have answered); assert only that `LICENSE` starts
      with `MIT License`.
    - _Requirements: 11.1, 11.4, 13.1, 13.3, 13.6_

  - [ ] 6.7 Write `tools/package_addon.ps1`
    - Implement the six steps of the design. Output `build/ps1_resurrect-<version>.zip`. Parameters:
      `-AllowPlaceholder`. Exit 7 when `LICENSE` still holds `<YOUR NAME>` and the switch is absent.
    - Verify the entry list (prefix, no game code, no `gdUnit4`, no `reports`, no `.godot/`), no backslash in
      any entry name, then print the count, size and SHA-256.
    - Must run on Windows PowerShell 5.1 and download nothing.
    - _Requirements: 11.3, 15.1, 15.2, 15.3, 15.4, 15.5, 15.6_

  - [ ] 6.8 Write `tools/addon_smoke.ps1` and `tools/addon_smoke/smoke_check.gd`
    - Implement the flow of the design: run `package_addon.ps1`, create the temp project under
      `[IO.Path]::GetTempPath()`, write the minimal `project.godot` and a one-mesh `smoke_scene.tscn`, unpack
      the zip, run `--headless --import`, run `smoke_check.gd` in `register` then `verify` mode, optional
      `-Windowed` pass (OpenGL 3 driver, 60 frames, scan the output for `SHADER ERROR`, `Shader global`,
      `does not exist`), always clean up in `finally` with the temp-path guard (exit 9 if the guard fails).
    - `smoke_check.gd` is typed GDScript: `register` prints `REGISTERED <n>` and expects 12; `verify`
      instances `PS1Viewport`, creates `PS1Settings`, calls `apply_to`, loads both demo scenes and the shader
      resources, prints `SMOKE_OK` or `SMOKE_FAIL <reason>`.
    - Print the caveat that a headless pass cannot compile shaders.
    - _Requirements: 16.1, 16.2, 16.3, 16.4, 16.5, 16.6, 17.3_

  - [ ] 6.9 Run the addon checks
    - Run `tools/package_addon.ps1` (with `-AllowPlaceholder` only if the holder is still open), then
      `tools/addon_smoke.ps1`, then `tools/addon_smoke.ps1 -Windowed` if a GPU session is available.
    - Expect `SMOKE_OK`, no `SCRIPT ERROR`, no shader error text in the windowed pass. If the windowed pass
      cannot run, record "windowed pass not run".
    - If the smoke test fails because of the globals (for example `register_missing()` errors in some state),
      apply the fallback in the design (settings-only path plus the README restart note), and re-run.
    - Keep outputs for task 8.1. Do not commit zips.
    - _Requirements: 12.3, 15.1, 15.4, 16.1, 16.2, 16.3, 16.4, 16.5, 17.3_

- [ ] 7. Root README and credits
  - [ ] 7.1 Create the root `README.md`
    - Content per Requirement 18.1 and 18.2: the pitch line "The PS1 is dead. We brought its GPU back to
      life.", a `PLAY_LINK_PLACEHOLDER` line (not a link), what each deliverable is, how to build the web
      version (the template gate, `tools/export_web.ps1`, `docs/web-build.md`), how to run the tests, the addon
      install pointer to `game/addons/ps1_resurrect/README.md` and the Addon_Zip script, the roadmap as "what
      comes next" only, the pre-hackathon note, and the credits (Screaming Brain Studios CC0 textures, the
      audio sources from `game/lost_souls/audio/CREDITS.md`, gdUnit4 6.2.3 by Mike Schulze under MIT,
      `@coding-solo/godot-mcp` 0.1.1 as a development tool, Claude's supporting role per
      `docs/kiro-usage.md`).
    - Do not add a video, social or live-build link. Do not claim the web build is live.
    - Link the licence file and say the licence holder is shown in `LICENSE`.
    - _Requirements: 18.1, 18.2, 18.3, 18.5_

  - [ ] 7.2 Write `game/tests/test_credits_coverage.gd`
    - For `res://lost_souls/audio/` and `res://lost_souls/textures/`, list `.ogg` and `.png` files (ignore
      `.import` and `.uid`) and assert each file name appears in the `CREDITS.md` of its folder. Report the
      missing file names.
    - Today every file is named (the original `hazard_stripe.png` and `ship_sign_exit.png` are named in the
      closing lines); if one is missing, report it as a finding and add the line to the `CREDITS.md`.
    - _Requirements: 18.4_

- [ ] 8. Documentation
  - [ ] 8.1 Update `docs/progress.md`
    - Append a session entry (system date) for this spec: what was built, the measured sizes (or "web export
      not run: templates missing"), the suite count, the smoke results, and the open items (copyright holder,
      host choice, stretch mode, `tools/` folder, release tag).
    - Add a `Not verified` list per Requirement 19.2.
    - Update the older lines "Web build still unverified (no export preset or web export templates yet)" only
      by appending "preset added in spec 9; still unverified in a browser". Do not delete history.
    - Remove the "fill in the LICENSE copyright holder" housekeeping line only if the User gave the name.
    - Keep CRLF endings; the diff shows only added or changed lines.
    - _Requirements: 5.5, 19.1, 19.2, 19.4, 19.5_

  - [ ] 8.2 Update `docs/kiro-usage.md`
    - Append one bullet: Kiro (web-export-and-addon-release spec, via spec-task-execution) built the Web
      preset, `tools/` scripts, `PS1Globals`, the boundary and release tests, the README files and the
      documents; note the shader-global registration as the key addon change; state that no game scene or
      script was edited; name Claude only where Claude contributed code in this spec (if none, say so).
    - Mention that the build was not run in a browser by the Agent.
    - _Requirements: 19.3_

- [ ] 9. USER CHECK: run the web build in Chrome and Firefox (human task, not executed by the Agent)
  - The User runs the Browser_Checklist from `docs/web-build.md` against `python -m http.server 8080
    --directory build/web` (and later against the hosted page), and reports each result. The Agent writes
    the User's words into `docs/progress.md` and the results table; unreported cells stay `NOT VERIFIED`.
  - If Tab moves focus, audio is silent after the first click, a shader error appears, or the frame rate is
    below 60, the Agent proposes the named fallback from the Web_Doc and waits for approval.
  - The User also uploads the build (Pages or itch.io), replaces `PLAY_LINK_PLACEHOLDER`, makes the repository
    public and enables Pages. These are not in the dependency graph.

- [ ] 10. Final checkpoint - Ensure all tests pass
  - Run the full headless gdUnit4 suite: expect the 315 baseline tests plus the new tests, 0 failures, 0
    errors, 0 orphans. Delete `game/reports/` and logs.
  - Run `git check-ignore .kiro` (expect no output) and `git ls-files .kiro | Select-Object -First 1` (expect a
    path), and `git check-ignore game/export_presets.cfg` (expect no output).
  - Run `git status --short` and confirm no zip, no `build/` file and no file outside the listed ones is
    staged. Report the commit plan: (1) preset, `.gitignore` and the two guard tests; (2) export script and
    `docs/web-build.md`; (3) `PS1Globals`, plugin and tests; (4) release files and README; (5) packaging and
    smoke scripts; (6) root README and credits test; (7) docs.
  - Report the outcome of each gate: templates (done or not), copyright holder (given or open), windowed pass
    (run or not), browser checks (NOT VERIFIED until reported).
  - Ask the User if questions arise.

## Notes

- **This spec has no optional tasks** (no sub-task is marked `*`). Every test, check and script run is
  required. The manual tasks 4 and 9 are human tasks, not optional ones, and are not in the dependency graph,
  like the manual checkpoint of the stalker spec.
- **Same-file sequences.** `docs/progress.md` and `docs/kiro-usage.md` are edited only in wave 7.
  `plugin.gd` is edited only by 6.1; `plugin.cfg`, `LICENSE` and `CHANGELOG.md` only by 6.4; the addon
  `README.md` only by 6.5; the root `README.md` only by 7.1. `.gitignore` only by 1.1.
- **Gated waves.** Waves 5 and 6 (tasks 5.1 and 5.2) wait for the User's template gate (task 4). If the gate
  is closed, skip them and say so; the other waves do not depend on them.
- **Wave 4 precedes the checkpoint.** Task 3 runs after wave 4. Task 10 runs after wave 7.
- **Property tests sit close to their code.** Properties 1 and 2 follow `PS1Globals` (6.1, 6.2); Property 3
  follows the matcher (6.3).
- **Spec-time facts.** The templates folder was empty, `game/export_presets.cfg` did not exist and the root
  `LICENSE` held `<YOUR NAME>` when this spec was written. Re-check each before acting.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2", "1.4", "6.1", "7.2"] },
    { "id": 1, "tasks": ["1.3", "2.1", "6.2", "6.3", "6.4"] },
    { "id": 2, "tasks": ["2.2", "2.3", "6.5", "6.7"] },
    { "id": 3, "tasks": ["6.6", "6.8", "7.1"] },
    { "id": 4, "tasks": ["6.9"] },
    { "id": 5, "tasks": ["5.1"] },
    { "id": 6, "tasks": ["5.2"] },
    { "id": 7, "tasks": ["8.1", "8.2"] }
  ]
}
```
