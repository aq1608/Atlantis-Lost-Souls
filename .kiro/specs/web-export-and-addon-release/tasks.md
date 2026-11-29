# Implementation Plan: web-export-and-addon-release

## Overview

This plan builds two releasable things without touching the game: a single-threaded web export of
*Atlantis: Lost Souls* (preset, export script, size and pack checks, a script that publishes the export to a
separate `gh-pages` branch, documentation, a browser checklist for the User) and a drop-in release of the
`ps1_resurrect` addon (version 1.0.0, licence, changelog, README, the `PS1Globals` registration, boundary
test, packaging script, empty-project smoke test). It also creates the root `README.md` and checks the
credits.

**Implementation language: GDScript for the addon script and the tests, PowerShell 5.1-compatible for the
`tools/` scripts** (the design gives concrete code for both, so no language question is needed).

**Branch:** `feature/web-export-and-addon-release`, created from the current `main` (level with
`origin/main`; PR #9 and PR #10 are merged). The only other branch the Agent touches is the local
`gh-pages` branch that `tools/publish_web.ps1` maintains. The feature branch is already on `origin` (at
`f42ce83`). Do not push or open a pull request unless the User asks; the one exception is task 11.6, where the
User authorised pushing the feature branch and `gh-pages` as normal fast-forwards.

**What the Agent does and what the User does.**
- Agent: files, tests, headless imports and exports, local zips, local scripts, a local HTTP check, and the
  local `gh-pages` branch (create and commit through the script).
- User only: run the web build in Chrome and Firefox (task 9), push `gh-pages`, enable Pages in the
  repository settings, make the repository public, confirm the browser checklist, push the release tag.
  The Agent never reports one of these as done.

**Decisions already made (do not ask again).**
- Copyright holder is `aq1608`, with no email address anywhere.
- GitHub Pages is the primary host. itch.io is optional and only if time allows (see Notes).
- The web build is never committed on `main` or on a feature branch. It goes to `gh-pages` only.
- Canvas stretch mode stays disabled. The held fallback (`canvas_items` with aspect `keep`) is not applied.
- The release tag is `v1.0.0`, local, created on 2 December and only after the User says the checklist
  passed (task 10).
- The export templates are installed (all 8 web zips in `4.7.2.stable`). No template gate remains. The export
  script keeps its exit-2 check as a safety.
- `.kiro/steering/structure.md` already has the one `tools/` line (added while writing this spec). Make no
  other edit to that file.

**Size budget.** Total 50 MB and `index.pck` 8 MB stay. The zip budget is about 15 MB, provisional: it is
derived from the wasm (39.5 MB in the User's test export, total about 40 MB, pck 0.6 MB) and is measured at
the first export, not assumed. If the measured zip is above 15 MB, report it and let the User decide.

**No game code changes.** No task edits a file under `game/lost_souls/` or `game/addons/gdUnit4/`. The only
`game/` files added are `game/export_presets.cfg`, the new addon files and the new tests. A game change
happens only if the User approves a named fallback from the Web_Doc, and that is a separate change request.

Order, following the design:
1. Repository hygiene, the Web preset and its two guard tests.
2. The export script, its negative runs, the first real export and a local HTTP check.
3. The publish script, its `-DryRun` checks and the local `gh-pages` branch.
4. Checkpoint.
5. The addon: globals registration, tests, release files, README, packaging, smoke test.
6. Root README and credits coverage.
7. Docs.
8. Final checkpoint, then the User's browser check and the User-gated tag.
9. Blocker fix (task 11, added after the first publish): set the main scene, guard it in the test and the export
   script, re-export, republish `gh-pages` from the new clean commit, update the docs, push. The User's
   browser check (task 9) runs against the rebuilt page, not the first one.

**Blocker found after the first publish.** `game/project.godot` had no `run/main_scene`, so the page showed only
"Can't run project: no main scene defined" and the first `gh-pages` commit (source `030f268`) could not start.
Task 11 fixes it with one added line, `run/main_scene="res://lost_souls/level/day1_scene.tscn"` under
`[application]`. This is the only `game/` file outside the listed ones that task 11 edits, and it edits no scene
and no script. Claude ran a scratch export with that line in a Chromium-based in-app browser: it loaded (WebGL 2,
single-threaded), the PS1 look rendered, Tab opened the panel and key 3 toggled fog. Pointer lock and audio are
NOT VERIFIED (that browser refuses pointer lock). The startup capture attempt logs a pointer-lock error before
the first click; the User checks in real Chrome and Firefox that the first click still captures.

Design points every task must honor:
- **Single-threaded only.** `variant/thread_support=false` and `variant/extensions_support=false`. No
  header, no `SharedArrayBuffer`, no `head_include` unless the User approves the Tab fallback.
- **Nothing is installed or downloaded.** No export template, addon or MCP server. Scripts download nothing.
- **No push, except task 11.6.** No Agent run passes `-Push`. `git push` appears only in task 11.6 (the User
  authorised the feature branch and `gh-pages`), always as a normal push after `git fetch origin`. Never
  force-push: no `--force`, no `--force-with-lease`, no `+` refspec.
- **Nothing is claimed that was not run.** Browser results, pointer lock, Tab focus, audio start, 3D panning,
  60 fps, shader compile in a browser, the Play link and the windowed smoke pass stay NOT VERIFIED until the
  User reports them.
- **Headless proves little about shaders.** A headless export or test cannot compile shaders (dummy
  renderer). Say so wherever a headless result is reported.
- **Never invent a checksum.** No email address in any file the Agent writes.
- **The addon stays free of game code.** The Boundary_Test, the zip entry check and the smoke project guard it.
- **One Godot process on `game/` at a time.** Tasks that run Godot against `game/` (imports, exports, test
  runs) must not run in parallel with each other.
- Project code rules for every GDScript task: static typing on every variable, parameter and return value;
  explicit types for locals (Variant inference is a parse error under warnings-as-errors); functions under 40
  lines; private members start with an underscore; no `get_node` in `_process`; `class_name` first when other
  scripts use it.
- After adding a script or scene, run `--headless --import` twice so `.uid` files exist, and commit the
  `.uid` files with their scripts.
- Keep CRLF line endings in existing docs; edits must show only added or changed lines in the diff.

## Tasks

- [x] 1. Repository hygiene and the Web preset
  - [x] 1.1 Stop ignoring the export preset
    - In `.gitignore`, delete the line `export_presets.cfg` and keep `build/`. Keep every other line and the
      line ending style. Do not add `docs/` or `build/` exceptions.
    - Verify: `git check-ignore -v game/export_presets.cfg` prints nothing, and
      `git check-ignore -v build/web/index.html` still prints the `build/` rule.
    - _Requirements: 1.6, 4.4, 22.10_

  - [x] 1.2 Write `game/export_presets.cfg`
    - Create the file with the `Web` preset from the design (`[preset.0]` and `[preset.0.options]`).
    - Before writing, fetch the Godot export documentation for the web platform and check each option name
      (`variant/thread_support`, `variant/extensions_support`, `html/canvas_resize_policy`,
      `html/focus_canvas_on_start`, `progressive_web_app/enabled`, `script_export_mode`, the encryption keys).
      Keep only options that exist in 4.x; if an option name differs, use the documented name and note the
      difference in the task report (the cfg format has no comments).
    - Leave `custom_template/*`, `html/custom_html_shell`, `html/head_include` and the encryption filters empty.
    - Do not run an export in this task. Check the file loads: `godot --headless --path game --quit-after 1`
      shows no export-preset error.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

  - [x] 1.3 Write `game/tests/test_web_export_config.gd`
    - `export_presets.cfg` sits in the project root, so read it with
      `FileAccess.open("res://export_presets.cfg", FileAccess.READ)` (or the globalized path if `res://`
      refuses the file) and pass the text to `ConfigFile.parse`. Parse `res://project.godot` with `ConfigFile.load`.
    - Assert every row of the "Preset keys the test asserts" table in the design, that `exclude_filter` holds
      the five patterns, that no encryption key exists, that `rendering/renderer/rendering_method` is
      `gl_compatibility`, that the `autoload` section has exactly `GameState` and `AudioManager`, and that
      `project.godot` has no `display/window/*` entries (Requirements 6.1 and 6.6: stretch stays disabled).
    - One assertion per behaviour, each with a message that names the key, so a drift is easy to read.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.7, 6.1_

  - [x] 1.4 Write `game/tests/test_web_safety_scan.gd`
    - Recursively read every `.gd` file under `res://lost_souls/` and `res://addons/ps1_resurrect/` (skip
      comment-only lines that start with `##` or `#`) and fail when a line contains `user://`,
      `HTTPRequest`, `HTTPClient`, `WebSocketPeer`, `StreamPeerTCP`, `PacketPeer`, `ENetMultiplayerPeer`,
      `JavaScriptBridge` or `OS.shell_open`. Report file and line.
    - Add a self-test on an in-memory string that proves the matcher catches one token and accepts clean text.
    - Today's search found no match, so the test must pass on the current tree; if it does not, report the
      match and stop.
    - _Requirements: 21.1_

- [x] 2. Export script, negative runs and the first real export
  - [x] 2.1 Write `tools/export_web.ps1`
    - Implement the nine steps and exit codes of the design (Resolve-Godot, Test-Templates, Clear-WebOutput,
      Invoke-Godot, Test-Output, Test-PackContents, Measure-Budget, New-ItchZip, `.nojekyll`).
    - Parameters: `-Godot`, `-SkipZip`, `-TemplateRoot` (default `$env:APPDATA\Godot\export_templates`).
      Fall back to `$env:GODOT_PATH`. No hard-coded user path.
    - The version check requires the `--version` output to start with `4.7.2.stable`.
    - The size check fails over 50 MB (total), 8 MB (pck) and 15 MB (zip, provisional).
    - The zip is written with `System.IO.Compression.ZipFile` and forward-slash entry names; `.nojekyll` is
      not in the zip. Delete only inside `build/web` after resolving and checking the path.
    - The script downloads nothing and prints the PowerShell and Godot versions it used.
    - Must run on Windows PowerShell 5.1 (no `??`, no ternary, no `-AsHashtable`).
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 4.1, 4.2, 5.1, 5.2, 5.3, 21.2_

  - [x] 2.2 Run the script's negative paths
    - Run `tools/export_web.ps1` with no `-Godot` and no `GODOT_PATH`: expect exit 1 and the message.
    - Create an empty folder under the OS temp folder and run `tools/export_web.ps1 -Godot <path from
      GODOT_PATH or .kiro/settings/mcp.json env> -TemplateRoot <that folder>`: expect exit 2, the instruction
      text, no version folders found, and no file written under `build/web/`. Delete the temp folder.
    - Do not move or rename the installed templates.
    - Record both outputs in the task report. Do not write progress.md here (task 7.2 does).
    - _Requirements: 2.1, 2.4, 2.5, 3.5, 3.7_

  - [x] 2.3 Run the first real export and the checks
    - Run `tools/export_web.ps1`. Expect exit 0, the four required files, a clean pack scan, the size table
      and the Itch_Zip.
    - Record the exact list of file names Godot wrote into `build/web/`. Check that every name matches the
      Export_Set pattern of the design (`index.html`, `index.js`, `index.wasm`, `index.pck`, icons,
      worklets). If a name does not match, record it for task 3.1 and do not widen the pattern here.
    - Open the zip entry list and confirm `index.html` has no folder prefix and no entry has a backslash.
    - Compare the measured sizes with the Size_Budget and with the User's test export (about 40 MB total,
      wasm 39.5 MB, pck 0.6 MB). State the measured zip size as a measurement. If the zip is above 15 MB, or
      any other number is over, report the three largest files and stop for the User; do not shrink assets.
    - Keep the full table for task 7.2. Do not commit `build/`.
    - Say in the report that the export ran headless and proves nothing about shader compilation.
    - _Requirements: 3.1, 3.3, 3.4, 4.1, 4.2, 5.1, 5.2, 5.3, 5.4, 5.5, 5.6_

  - [x] 2.4 Check the build over a plain local server
    - Start `python -m http.server 8080 --directory build/web` as a background process, request
      `/index.html`, `/index.js`, `/index.wasm` and `/index.pck` with `Invoke-WebRequest`, and confirm each
      answers 200, the wasm file has content type `application/wasm`, and the response has no
      `Cross-Origin-Opener-Policy` or `Cross-Origin-Embedder-Policy` header. Then stop the server.
    - Report that this is an HTTP check only; the game was not run in a browser.
    - _Requirements: 4.3, 9.1_

- [x] 3. Publish script and the local gh-pages branch
  - [x] 3.1 Write `tools/publish_web.ps1`
    - Implement the ten steps, the Export_Set pattern, the required list and the exit codes of the design.
      Parameters: `-SourceDir` (default `build/web`), `-Branch` (default `gh-pages`), `-DryRun`, `-Push`.
    - All git writes happen in a temporary worktree under `[IO.Path]::GetTempPath()`, removed in a `finally`
      block with the temp-path guard (exit 13). The script never runs `git checkout`, `git switch`, `git
      reset` or `git stash` in the main checkout and never edits git config.
    - First run creates the orphan branch (`worktree add --detach`, then `checkout --orphan`, then
      `git rm -rf`). Later runs add one commit on top. No change means "up to date" and no commit.
    - Commit message: `Publish web build from <short hash>` with `-dirty` when the tree has changes.
    - Compare `HEAD` and `git status --porcelain` before and after (exit 12 on a difference).
    - Push only with `-Push`: `git push origin <branch>` and nothing else; no `--force` anywhere in the file.
    - If task 2.3 recorded an export file name that the pattern rejects, extend the pattern for exactly those
      names and say so in the report.
    - Must run on Windows PowerShell 5.1; downloads nothing; prints the git and PowerShell versions.
    - _Requirements: 22.1, 22.2, 22.3, 22.4, 22.5, 22.6, 22.7, 22.8, 22.9_

  - [x] 3.2 Check the publish script's output tree with `-DryRun`
    - Run `tools/publish_web.ps1 -DryRun` on the real `build/web`: expect exit 0, a listing that contains
      only Export_Set names with sizes, `.nojekyll` among them, and the planned commit message. Confirm with
      `git status --porcelain` and `git branch --list gh-pages` that nothing changed.
    - Create a folder under the OS temp folder with copies of the four required files plus a stray
      `notes.md`, and run `tools/publish_web.ps1 -DryRun -SourceDir <that folder>`: expect exit 10 and
      `notes.md` named. Repeat with a sub-folder and with a missing `index.wasm`: expect exit 10 each time.
      Delete the temp folder.
    - Record the three outputs in the task report.
    - _Requirements: 22.2, 22.3, 22.11_

  - [x] 3.3 Create the local gh-pages branch and verify it
    - Run `tools/publish_web.ps1` without `-Push`. Before it, record `git rev-parse HEAD`,
      `git branch --show-current` and `git status --porcelain`.
    - Verify after: `git ls-tree -r --name-only gh-pages` lists only Export_Set names; the first commit has no
      parent (`git rev-list --max-parents=0 gh-pages` returns the tip); the message names the source hash;
      `git worktree list` shows no leftover worktree and the temp folder is gone; HEAD, current branch and
      status equal the recorded values; `git ls-tree -r --name-only HEAD` has no `build/` entry;
      `git check-ignore -v build/web/index.html` still prints the `build/` rule.
    - Run the script a second time: expect "up to date" and no new commit.
    - Do not push `gh-pages` and do not pass `-Push`. Tell the User in the report that pushing and enabling
      Pages are theirs.
    - _Requirements: 22.4, 22.5, 22.6, 22.7, 22.8, 22.9, 22.10_

- [x] 4. Checkpoint - Ensure all tests pass
  - Run the full headless gdUnit4 suite (`addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`
    from `game/`) after waves 0 to 4 of the graph (through task 3.3). Expect the Baseline_Suite plus the new tests,
    0 failures, 0 orphans. Delete `game/reports/` and any log afterwards.
  - Ask the User if questions arise.

- [x] 5. Addon release
  - [x] 5.1 Add `ps1_globals.gd` and update `plugin.gd`
    - Create `game/addons/ps1_resurrect/ps1_globals.gd` exactly as in the design (`DEFS`, `missing`,
      `server_type`, `register_missing`), statically typed, each function under 40 lines.
    - Replace `plugin.gd` with the `_enable_plugin` / `_disable_plugin` version of the design.
    - Run `--headless --import` twice and keep the `.uid` files. Do not touch `ps1_settings.gd`, `ps1_math.gd`
      or any shader.
    - Check `register_missing()` once in a throwaway project in the OS temp folder (no globals): it adds 12 and
      does not error. Delete the temp folder.
    - _Requirements: 12.1, 12.3, 12.4, 12.5, 12.7_

  - [x] 5.2 Write `game/tests/test_ps1_globals.gd`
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

  - [x] 5.3 Write `game/tests/test_addon_boundary.gd`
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

  - [x] 5.4 Update `plugin.cfg`, add `CHANGELOG.md` and `LICENSE`, set the holder
    - `plugin.cfg`: `version="1.0.0"`, `author="aq1608"` (no email), and the new description of the design.
      Keep `script="plugin.gd"`.
    - `CHANGELOG.md`: Keep a Changelog form, one `[1.0.0] - <system date>` entry listing the eight quirks,
      `PS1Settings`, `PS1Viewport`, `PS1Math`, the globals registration and the demo scenes. Read the date
      from the system clock. No email address.
    - `LICENSE` (addon): the MIT text with `Copyright (c) 2026 aq1608`. In the same commit replace
      `<YOUR NAME>` in the root `LICENSE` with `aq1608` and keep everything else in that file unchanged.
    - Run `rg "<YOUR NAME>"` and a search for an email pattern over the root `LICENSE` and the addon folder:
      both must print nothing. GDScript annotations such as `@tool` do not count as email addresses.
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.6_

  - [x] 5.5 Rewrite the addon `README.md`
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
    - Licence section: MIT, holder `aq1608`, no email address.
    - Screenshot placeholder list (names, scene, state; no embedded images). Known limit about z-buffer and
      polygon sorting.
    - _Requirements: 12.5, 12.6, 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.8, 17.2_

  - [x] 5.6 Write `game/tests/test_addon_release_files.gd`
    - Assert: `plugin.cfg` version is `1.0.0`, its author is `aq1608` and its script exists; both `LICENSE`
      files start with `MIT License` and contain `aq1608`; `CHANGELOG.md` exists and has a `[1.0.0]` heading;
      the README contains the required section headings in the required order; every `PS1Settings` field
      named in the README quirks table is an actual property of `PS1Settings`; the README contains no `â€`,
      no `Ã` and no byte order mark.
    - Assert that the root `LICENSE`, the addon `LICENSE`, `plugin.cfg`, `README.md` and `CHANGELOG.md`
      contain neither `<YOUR NAME>` nor an email address. Use a regex that needs text before the `@` and a
      dotted domain after it, and add a self-test showing that `@tool` and `@export` are accepted and
      `someone@example.com` is rejected.
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.5, 13.1, 13.3, 13.6, 13.8_

  - [x] 5.7 Write `tools/package_addon.ps1`
    - Implement the steps of the design. Output `build/ps1_resurrect-<version>.zip`. Parameters:
      `-AddonDir` and `-LicensePath` (defaults point at the repository; a negative check overrides them).
      There is no placeholder switch.
    - `Test-Holder` scans the root `LICENSE` and every text file under the addon for `<YOUR NAME>` and for an
      email address, prints file and line, and exits 7 before writing the zip.
    - Verify the entry list (prefix, no game code, no `gdUnit4`, no `reports`, no `.godot/`), no backslash in
      any entry name, then print the count, size and SHA-256.
    - Must run on Windows PowerShell 5.1 and download nothing.
    - _Requirements: 11.5, 11.6, 15.1, 15.2, 15.3, 15.4, 15.5, 15.6_

  - [x] 5.8 Write `tools/addon_smoke.ps1` and `tools/addon_smoke/smoke_check.gd`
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

  - [x] 5.9 Run the addon checks
    - Run `tools/package_addon.ps1` (expect exit 0), then a negative run: copy the addon folder and the root
      `LICENSE` to a temp folder, put `<YOUR NAME>` in one copy and an email-shaped string in another, run
      the script with `-AddonDir` and `-LicensePath` pointing at them: expect exit 7 each time with the file
      and line. Delete the temp folder.
    - Run `tools/addon_smoke.ps1`, then `tools/addon_smoke.ps1 -Windowed` if a GPU session is available.
    - Expect `SMOKE_OK`, no `SCRIPT ERROR`, no shader error text in the windowed pass. If the windowed pass
      cannot run, record "windowed pass not run".
    - If the smoke test fails because of the globals (for example `register_missing()` errors in some state),
      apply the fallback in the design (settings-only path plus the README restart note), and re-run.
    - Keep outputs for task 7.2. Do not commit zips.
    - _Requirements: 11.5, 12.3, 15.1, 15.4, 16.1, 16.2, 16.3, 16.4, 16.5, 17.3_

- [x] 6. Root README and credits
  - [x] 6.1 Create the root `README.md`
    - Content per Requirement 18.1 and 18.2: the pitch line "The PS1 is dead. We brought its GPU back to
      life.", a `PLAY_LINK_PLACEHOLDER` line (not a link), what each deliverable is, how to build the web
      version (`tools/export_web.ps1`, `tools/publish_web.ps1`, `docs/web-build.md`), how to run the tests,
      the addon install pointer to `game/addons/ps1_resurrect/README.md` and the Addon_Zip script, the
      roadmap as "what comes next" only, the pre-hackathon note, and the credits (Screaming Brain Studios CC0
      textures, the audio sources from `game/lost_souls/audio/CREDITS.md`, gdUnit4 6.2.3 by Mike Schulze under
      MIT, `@coding-solo/godot-mcp` 0.1.1 as a development tool, Claude's supporting role per
      `docs/kiro-usage.md`).
    - Licence line: MIT, holder `aq1608`. No email address, no video, social or live-build link. Do not claim
      the web build is live.
    - _Requirements: 18.1, 18.2, 18.3, 18.5_

  - [x] 6.2 Write `game/tests/test_credits_coverage.gd`
    - For `res://lost_souls/audio/` and `res://lost_souls/textures/`, list `.ogg` and `.png` files (ignore
      `.import` and `.uid`) and assert each file name appears in the `CREDITS.md` of its folder. Report the
      missing file names.
    - Today every file is named (the original `hazard_stripe.png` and `ship_sign_exit.png` are named in the
      closing lines); if one is missing, report it as a finding and add the line to the `CREDITS.md`.
    - _Requirements: 18.4_

- [x] 7. Documentation
  - [x] 7.1 Write `docs/web-build.md`
    - Sections: Status (all browser results NOT VERIFIED); Export templates (installed; the exit-2 safety, file
      name `Godot_v4.7.2-stable_export_templates.tpz`, expected `web_nothreads_release.zip`, the
      `SHA512-SUMS.txt` checksum note, what to do if missing, and a statement that the Agent does not
      install them); Build (`tools/export_web.ps1` command, outputs, the measured numbers from task 2.3 and
      the provisional 15 MB zip budget); Publish and hosting (primary: `tools/publish_web.ps1 -DryRun`, then
      the run, then the User's `-Push` or `git push origin gh-pages`, then the User's Pages setting `Deploy
      from a branch`, `gh-pages`, `/ (root)`; optional, only if time allows: itch.io steps with viewport
      1152 x 648, fullscreen button, the SharedArrayBuffer option off; all marked User actions); Local test
      (`python -m http.server 8080 --directory build/web`, `http://localhost:8080/`); Canvas and window facts
      (Requirement 6.4) with the held stretch fallback (`canvas_items`, aspect `keep`, not applied, needs
      approval); Shader review table (the nine rows of the design, status `Reviewed by reading`, the headless
      caveat); Browser checklist and results table (every item of Requirement 9.2 for Chrome and Firefox,
      every cell `NOT VERIFIED`); Tab and audio fallbacks (Requirements 7.5 and 7.6, marked "needs your
      approval"); Performance fallback list (the six items of Requirement 10.1, in order, each with its look
      impact); Submission checklist table (Requirement 20.1 and 20.2, with owner); Release tag steps
      (Requirement 23); Asset Library note; Risks.
    - Review the five shader files by reading them before filling the table; list any feature that is not in
      the design table.
    - Do not write any checksum value. Do not mark any browser cell as passed. No email address.
    - _Requirements: 2.2, 2.3, 4.5, 4.6, 5.6, 6.4, 6.5, 6.6, 7.5, 7.6, 8.1, 8.2, 8.3, 8.4, 8.6, 9.1, 9.2, 9.3, 9.4, 9.5, 10.1, 10.2, 10.3, 10.4, 20.1, 20.2, 20.4, 23.1, 23.2, 23.3, 23.4_

  - [x] 7.2 Update `docs/progress.md`
    - Append a session entry (system date) for this spec: what was built, the measured sizes from task 2.3
      (compared with the User's test export), the gh-pages branch state (local only, not pushed), the suite
      count, the smoke results, and the open User items (push `gh-pages`, enable Pages, repository visibility,
      browser checklist, tag push).
    - Add a `Not verified` list per Requirement 19.2.
    - Update the older lines "Web build still unverified (no export preset or web export templates yet)" only
      by appending "preset added in spec 9; still unverified in a browser". Do not delete history.
    - Remove the "fill in the LICENSE copyright holder" housekeeping line (the holder is now `aq1608`).
    - Keep CRLF endings; the diff shows only added or changed lines.
    - _Requirements: 5.5, 19.1, 19.2, 19.4, 19.5_

  - [x] 7.3 Update `docs/kiro-usage.md`
    - Append one bullet: Kiro (web-export-and-addon-release spec, via spec-task-execution) built the Web
      preset, the `tools/` scripts (export, publish to gh-pages, addon zip, smoke), `PS1Globals`, the boundary
      and release tests, the README files and the documents; note the shader-global registration as the key
      addon change; state that no game scene or script was edited; name Claude only where Claude contributed
      code in this spec (if none, say so).
    - Mention that the build was not run in a browser by the Agent.
    - _Requirements: 19.3_

- [x] 8. Final checkpoint - Ensure all tests pass
  - Run the full headless gdUnit4 suite: expect the Baseline_Suite plus the new tests, 0 failures, 0
    errors, 0 orphans. Delete `game/reports/` and logs.
  - Run `git check-ignore .kiro` (expect no output) and `git ls-files .kiro | Select-Object -First 1` (expect a
    path), `git check-ignore game/export_presets.cfg` (expect no output), and `git check-ignore -v
    build/web/index.html` (expect the `build/` rule).
  - Run `git diff main -- .kiro/steering/structure.md` and confirm exactly one added line, the `tools/` line.
  - Run `git status --short` and confirm no zip, no `build/` file and no file outside the listed ones is
    staged. Run `git ls-tree -r --name-only gh-pages` and confirm Export_Set names only. Confirm there is no
    `origin/gh-pages` created by the Agent and no `v1.0.0` tag yet.
  - Report the commit plan: (1) preset, `.gitignore` and the two guard tests; (2) export script and its run
    notes; (3) publish script; (4) `PS1Globals`, plugin and tests; (5) release files, holder and README;
    (6) packaging and smoke scripts; (7) root README and credits test; (8) docs.
  - Report the outcome of each open item: windowed pass (run or not), gh-pages push (User), Pages (User),
    browser checks (NOT VERIFIED until reported), tag (waiting).
  - Ask the User if questions arise.

- [~] 9. USER CHECK: run the web build in Chrome and Firefox (human task, not executed by the Agent)
  - The User runs the Browser_Checklist from `docs/web-build.md` against `python -m http.server 8080
    --directory build/web` (and later against the Pages URL), and reports each result. The Agent writes the
    User's words into `docs/progress.md` and the results table; unreported cells stay `NOT VERIFIED`.
  - If Tab moves focus, audio is silent after the first click, a shader error appears, the HUD or panel is
    the wrong size, or the frame rate is below 60, the Agent proposes the named fallback from the Web_Doc
    (for the size case: stretch mode `canvas_items` with aspect `keep`) and waits for approval. No fallback
    is applied before that.
  - The User also pushes `gh-pages`, enables Pages, replaces `PLAY_LINK_PLACEHOLDER` and makes the repository
    public. These are not in the dependency graph.

- [~] 10. USER-GATED: create the local release tag `v1.0.0` (not queued; runs only on the User's word)
  - Do not start this task until the User says the browser checklist passed. Never tag before that.
  - Check the system date. The tag is created on 2 December. If the date is different, report it and do not
    tag.
  - Check that `game/addons/ps1_resurrect/plugin.cfg` reads `version="1.0.0"` and that the commit the User
    names exists (`git rev-parse --verify <commit>`). Then create an annotated local tag:
    `git tag -a v1.0.0 <commit> -m "Atlantis: Lost Souls and PS1 Resurrect 1.0.0"`.
  - Do not push the tag. The User pushes it. Record the tag and the commit hash in `docs/progress.md`.
  - This task is not in the dependency graph.
  - _Requirements: 23.1, 23.2, 23.3, 23.4_

- [ ] 11. Blocker fix: main scene
  - [~] 11.1 Add the main scene line and the test
    - Read `[application]` in `game/project.godot` first. Insert the single line
      `run/main_scene="res://lost_souls/level/day1_scene.tscn"` after the last key of that section by a text
      edit (not through the Godot editor, which rewrites the file). Keep the line endings. Nothing else in the
      file changes; confirm with `git diff game/project.godot` that exactly one line is added.
    - Write `game/tests/test_main_scene.gd` (typed GDScript, functions under 40 lines). It parses
      `res://project.godot` with `ConfigFile`, asserts `application/run/main_scene` equals
      `res://lost_souls/level/day1_scene.tscn`, asserts `ResourceLoader.exists` on that path, loads it as a
      `PackedScene`, instantiates it, asserts the node is not null and frees it (no orphan). One assertion per
      behaviour, each message names the key or the path. Do not add the node to the tree.
    - Run `--headless --import` twice (keep the new `.uid`), then the new test alone, then confirm the
      assertions fail when the line is absent by reading the test logic (do not edit the repository file to
      try it). Headless proves nothing about shaders; say so in the report.
    - Commit: `fix: set run/main_scene so the web build starts`, with the test.
    - _Requirements: 24.1, 24.2, 24.3, 24.4_

  - [~] 11.2 Add the guard to `tools/export_web.ps1` and run its negative paths
    - Add the parameter `-ProjectFile` (default `game/project.godot` under the repository root) and the
      function `Test-MainScene` of the design. Call it right after `Resolve-Godot` and before `Test-Templates`
      and `Clear-WebOutput`. Parse `[application]` for `run/main_scene`; exit 8 with a message when the key is
      absent, the value does not start with `res://`, or the file is missing under the project folder. Keep
      the script runnable on Windows PowerShell 5.1 and every existing exit code unchanged.
    - Negative path 1 (no repository edit): copy `game/project.godot` to a folder under the OS temp folder,
      delete the `run/main_scene` line from the copy, run `tools/export_web.ps1 -Godot <path> -ProjectFile
      <copy>`: expect exit 8, the message, and nothing written under `build/web/`.
    - Negative path 2: another temp copy with `run/main_scene="res://lost_souls/level/nope.tscn"`: expect exit 8.
    - Positive path: run `tools/export_web.ps1 -Godot <path> -TemplateRoot <empty temp folder>` against the
      real project: the guard passes and the run reaches exit 2 (templates), which shows the guard did not
      block a valid project. Delete the temp folders. Record the three outputs in the task report.
    - Confirm `git status --porcelain` shows only `tools/export_web.ps1` as changed, then commit:
      `fix(tools): export_web refuses to export without a main scene (exit 8)`.
    - _Requirements: 24.5, 24.6_

  - [~] 11.3 Re-export and re-check
    - Precondition: `git status --porcelain` prints nothing (tasks 11.1 and 11.2 committed). Record
      `git rev-parse --short HEAD`; this is the new source hash.
    - Run `powershell tools/export_web.ps1` (the Godot path from `GODOT_PATH` or the MCP settings, no
      hard-coded path). Expect exit 0, the clean pack scan the script performs, the size table within the
      Size_Budget, and the Itch_Zip.
    - Re-check the budgets against the first export and the User's test export, and report any difference.
      Re-list `build/web/` and confirm the same 10 file names that task 2.3 recorded and that every name
      matches the Export_Set pattern.
    - Repeat the local HTTP check of task 2.4 (`python -m http.server 8080 --directory build/web` as a
      background process, status 200 for the four main files, wasm content type `application/wasm`, no
      `Cross-Origin-Opener-Policy` or `Cross-Origin-Embedder-Policy` header), then stop the server.
    - Say in the report that this is a headless export and an HTTP check, not a run in a browser, and that
      `git status --porcelain` is still empty (`build/` is ignored). Do not commit `build/`.
    - _Requirements: 25.1, 25.2, 5.1, 5.2, 5.3, 4.3_

  - [~] 11.4 Republish `gh-pages` from the new clean commit
    - Precondition: `git status --porcelain` prints nothing and `HEAD` is the commit recorded in 11.3. Record
      `git rev-parse gh-pages` (the first publish, source `030f268`), `HEAD`, the current branch and the
      porcelain text.
    - Run `tools/publish_web.ps1 -DryRun`: expect exit 0 and Export_Set names only. Then run
      `tools/publish_web.ps1` without `-Push`.
    - Verify: `git log --oneline gh-pages` shows two commits; the new one has the old tip as its parent and its
      message is `Publish web build from <new short hash>` with no `-dirty`; `git ls-tree -r --name-only
      gh-pages` lists only Export_Set names, `.nojekyll` included; `git worktree list` shows no leftover; HEAD,
      branch and status equal the recorded values.
    - Run the script a second time: expect "up to date" and no third commit. Do not pass `-Push` and do not run
      `git push` here (task 11.6 pushes).
    - _Requirements: 25.3, 22.4, 22.5, 22.6, 22.7, 22.8, 22.10_

  - [~] 11.5 Update `docs/web-build.md` and `docs/progress.md`
    - `docs/web-build.md`: add the two checklist rows of the design at the top of the Browser_Checklist, for
      Chrome and Firefox, each cell `NOT VERIFIED`: "Page starts: the first corridor appears and no 'Can't
      run project: no main scene defined' screen is shown" and "First click captures the mouse (pointer
      lock); the console may show one pointer-lock error before the first click, which is the startup capture
      attempt". Add a second table labelled "Chromium-based in-app browser, local server": loads = OK,
      renders = OK, Tab panel opens = OK, key toggle (key 3, fog) = OK, pointer lock = NOT VERIFIED, audio =
      NOT VERIFIED, every other row NOT VERIFIED until the User checks. State that this browser refuses pointer
      lock and that the User must check in real Chrome and Firefox that the first click still captures. Add
      the exit 8 guard to the Build section.
    - `docs/progress.md`: append a session entry (system date) that notes the blocker (no `run/main_scene`),
      the fix (one line), the guards (`test_main_scene.gd`, exit 8), that the first `gh-pages` commit (source
      `030f268`) could not start, the new source hash, the new measured sizes from 11.3, the `gh-pages`
      two-commit state, and that the feature branch was already on `origin` at `f42ce83`. Keep the Not
      verified list: browser runs, pointer lock, audio, the first-click capture, 60 fps.
    - Correct any line in these two files that says the feature branch was not on `origin`.
    - Keep CRLF endings; the diff shows only added or changed lines. Do not mark any browser cell as passed
      beyond the four Claude results above. No email address.
    - Commit the docs on top of the fix commit (the exported content does not change).
    - _Requirements: 25.10, 25.11, 25.12, 9.5, 9.6, 19.1, 19.2_

  - [~] 11.6 Run the whole suite and push the feature branch and `gh-pages`
    - Run the full headless gdUnit4 suite (`addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`
      from `game/`): expect the earlier total plus the new `test_main_scene.gd` tests, 0 failures, 0 errors,
      0 orphans. Delete `game/reports/` and logs afterwards.
    - Run `git status --short` (clean) and `git fetch origin`. Push the feature branch with
      `git push origin feature/web-export-and-addon-release` (normal push, expected fast-forward from
      `f42ce83`).
    - `gh-pages`: if `git ls-remote --heads origin gh-pages` prints nothing, run `git push origin gh-pages`.
      Otherwise run `git merge-base --is-ancestor origin/gh-pages gh-pages`; on success run
      `git push origin gh-pages`; on failure stop and report both tips, and push nothing.
    - Never pass `--force`, `--force-with-lease` or a `+` refspec. Do not open a pull request. Do not create
      or push a tag.
    - Confirm with `git ls-remote --heads origin` that both tips equal the local tips and report them. Tell the
      User that enabling Pages (`Deploy from a branch`, `gh-pages`, `/ (root)`) and the browser checks of
      task 9 are theirs.
    - _Requirements: 25.4, 25.5, 25.6, 25.7, 25.8, 25.9, 21.5_

## Notes

- **This spec has no optional tasks** (no sub-task is marked `*`). Every test, check and script run is
  required. Tasks 9 and 10 are User-gated, not optional, and are not in the dependency graph, like the manual
  checkpoint of the stalker spec. Task 10 is never queued by default.
- **itch.io is a stretch, not a task.** It is optional and only if time allows after Pages works and the
  browser checklist has passed on the Pages build. The Agent prepares the Itch_Zip (task 2.1 builds it unless
  `-SkipZip`) and writes the upload steps into `docs/web-build.md` (task 7.1). The upload, the viewport
  setting and the page are the User's. It is not on the critical path and nothing waits for it.
- **Task 11 order and the User's tasks.** Tasks 9 and 10 stay the User's and stay out of the dependency graph.
  Task 11 is queued after task 8 in waves 7 to 12, one task per wave, because each step needs the previous
  commit or build. The User's browser check (task 9) should be run against the page republished by task 11.
  The earlier notes that say the Agent never pushes were true for tasks 1 to 8 (the check in task 8 that no
  `origin/gh-pages` exists reflects that time); task 11.6 is the one authorised push.
- **Task 11 files.** `game/project.godot` (one added line, 11.1 only), `game/tests/test_main_scene.gd` (11.1),
  `tools/export_web.ps1` (11.2 only), `docs/web-build.md` and `docs/progress.md` (11.5 only).
- **Templates.** The 4.7.2 web templates are installed; there is no gate. If `tools/export_web.ps1` ever exits
  with code 2, report it and stop; do not install anything.
- **Same-file sequences.** `docs/progress.md` and `docs/kiro-usage.md` are edited only in the last waves.
  `plugin.gd` is edited only by 5.1; `plugin.cfg`, both `LICENSE` files and `CHANGELOG.md` only by 5.4; the
  addon `README.md` only by 5.5; the root `README.md` only by 6.1; `.gitignore` only by 1.1;
  `.kiro/steering/structure.md` by nobody (already done).
- **Godot on `game/` runs alone.** Task 2.3 (export on `game/`) shares wave 2 only with tasks that write
  files; if task 5.6 or any other task in the same wave runs the gdUnit4 suite, run it after 2.3 finishes.
  Task 5.9 runs Godot only on a temporary project.
- **Git work.** Tasks 3.2 and 3.3 use git on the repository; do not run them at the same time as a commit.
  Task 3.3 is the only task that creates the `gh-pages` branch.
- **Property tests sit close to their code.** Properties 1 and 2 follow `PS1Globals` (5.1, 5.2); Property 3
  follows the matcher (5.3).
- **Spec-time facts.** The templates were installed, `game/export_presets.cfg` did not exist and the root
  `LICENSE` held `<YOUR NAME>` when this spec was written. Re-check each before acting.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2", "1.4", "2.1", "3.1", "5.1", "5.3", "5.4"] },
    { "id": 1, "tasks": ["1.3", "2.2", "5.2", "5.5", "5.7", "6.1", "6.2"] },
    { "id": 2, "tasks": ["2.3", "5.6", "5.8"] },
    { "id": 3, "tasks": ["2.4", "3.2", "5.9"] },
    { "id": 4, "tasks": ["3.3"] },
    { "id": 5, "tasks": ["7.1"] },
    { "id": 6, "tasks": ["7.2", "7.3"] },
    { "id": 7, "tasks": ["11.1"] },
    { "id": 8, "tasks": ["11.2"] },
    { "id": 9, "tasks": ["11.3"] },
    { "id": 10, "tasks": ["11.4"] },
    { "id": 11, "tasks": ["11.5"] },
    { "id": 12, "tasks": ["11.6"] }
  ]
}
```
