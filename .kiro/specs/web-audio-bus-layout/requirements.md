# Requirements Document

## Introduction

The `web-audio-bus-layout` feature is a **blocker fix** for the published web build of *Atlantis: Lost Souls*. The live `gh-pages` build has no sound.

**Cause (confirmed by Claude on the live `gh-pages` build).** `AudioManager._ensure_buses()` in `game/lost_souls/audio/audio_manager.gd` creates the `Ambience` and `SFX` buses at runtime with `AudioServer.add_bus()` and `AudioServer.set_bus_send()`. In the Web export (Sample playback) Godot then wires the Master bus output back into both new buses. The Web Audio graph forms a loop (Ambience, then Master, then Ambience). Chromium mutes a Web Audio loop that has no delay, so the destination receives 0.0 even though the `AudioContext` runs and the ambience sample is started. Desktop is unaffected because it does not use the Web Audio graph.

**Fix.** Declare the two buses in a bus layout file that the engine loads at startup: `game/default_bus_layout.tres` with bus 1 `Ambience` and bus 2 `SFX`, both at `volume_db` 0.0, both sending to `Master`. `AudioManager._ensure_buses()` stays as a fallback and skips buses that already exist. Claude verified exactly this layout in a scratch Web export of `14f8831`: no loop in the graph, output peak about 0.5 (was 0.0), ambience and the stalker steps both play, and the ambience was still playing at 94 s (Godot restarts the 80.6 s sample).

**Scope.** One new data file, one new test file, a re-export, a republish of `gh-pages`, and two doc edits. No script, scene, shader, addon or `project.godot` change. Audio stays NOT VERIFIED until the User hears it in real Chrome and Firefox; those checks remain tasks 9 and 10 of the `web-export-and-addon-release` spec and are not part of this spec.

**Builds on:** `audio-atmosphere` (AudioManager, bus names, `DEFAULT_BUS_DB`) and `web-export-and-addon-release` (`export_web.ps1`, `publish_web.ps1`, `docs/web-build.md`). Both are consumed unchanged.

## Glossary

- **Bus_Layout**: The new file `game/default_bus_layout.tres`, an `AudioBusLayout` resource.
- **AudioManager**: The existing autoload at `game/lost_souls/audio/audio_manager.gd`, consumed unchanged.
- **Fallback**: `AudioManager._ensure_buses()`, which creates a missing Ambience or SFX bus and skips an existing one.
- **Ambience_Bus**: The bus named `Ambience` (bus index 1 in the Bus_Layout).
- **SFX_Bus**: The bus named `SFX` (bus index 2 in the Bus_Layout).
- **Master_Bus**: The bus named `Master` (bus index 0), which has no send.
- **Audio_Loop**: A cycle in the Web Audio graph in which a bus output reaches its own input, for example Ambience, then Master, then Ambience.
- **Layout_Test**: The new gdUnit4 suite `game/tests/test_audio_bus_layout.gd`.
- **Web_Export**: The output of `tools/export_web.ps1` in `build/web/`.
- **Pack**: The file `build/web/index.pck`.
- **Publish_Script**: `tools/publish_web.ps1`.
- **Web_Doc**: `docs/web-build.md`.
- **Progress_Log**: `docs/progress.md`.
- **Agent**: The AI builder working on this spec.
- **User**: The human owner, who alone confirms sound in a real browser.

## Requirements

### Requirement 1: Bus layout file

**User Story:** As a judge, I want the buses declared in a file the engine loads at startup, so that the Web Audio graph has no loop and the page makes sound.

#### Acceptance Criteria

1. THE Bus_Layout SHALL exist at `game/default_bus_layout.tres` with the header `[gd_resource type="AudioBusLayout" format=3]`.
2. THE Bus_Layout SHALL declare bus 1 with name `Ambience` and bus 2 with name `SFX`.
3. THE Bus_Layout SHALL set `volume_db` to 0.0 on bus 1 and on bus 2.
4. THE Bus_Layout SHALL set `send` to `&"Master"` on bus 1 and on bus 2.
5. THE Bus_Layout SHALL declare no effect on any bus, with `mute`, `solo` and `bypass_fx` all false.
6. THE Bus_Layout SHALL declare no `send` for the Master_Bus.
7. WHEN `project.godot` has no `audio/buses/default_bus_layout` key, THE engine SHALL load `res://default_bus_layout.tres` at startup, so THE Agent SHALL add no line to `project.godot`.
8. IF a headless load of the Bus_Layout does not return an `AudioBusLayout`, or applying it does not give three buses, THEN THE Agent SHALL stop and report the finding instead of editing the file to fit.

### Requirement 2: Buses exist at startup

**User Story:** As a developer, I want the buses to exist before AudioManager runs, so that the runtime creation path that forms the loop is never taken in the Web_Export.

#### Acceptance Criteria

1. WHEN the project starts, THE AudioServer SHALL hold the Master_Bus, the Ambience_Bus and the SFX_Bus, in that index order, before `AudioManager.start()` is called.
2. WHEN the project starts, THE Ambience_Bus and THE SFX_Bus SHALL each have a send equal to `Master`.
3. WHEN the project starts, THE Master_Bus SHALL have an empty send.
4. WHEN the project starts, THE Ambience_Bus and THE SFX_Bus SHALL each have `volume_db` 0.0.
5. WHEN the Layout_Test applies the Bus_Layout to the AudioServer, THE AudioServer SHALL hold exactly the three buses of criteria 1 to 4 with no call to the Fallback.
6. WHEN the Layout_Test ends, THE Layout_Test SHALL restore the bus layout that was active when it started.

### Requirement 3: Fallback and AudioManager behaviour unchanged

**User Story:** As a developer, I want the existing audio behaviour to stay as it is, so that the fix changes only how the buses come into existence.

#### Acceptance Criteria

1. WHEN the Bus_Layout supplies the buses, THE Fallback SHALL leave the bus count unchanged however often it is called.
2. IF the Bus_Layout buses are absent, THEN THE Fallback SHALL create the Ambience_Bus and the SFX_Bus with a send of `Master`.
3. WHEN `AudioManager.reset()` runs, THE AudioManager SHALL set the Master_Bus to `DEFAULT_BUS_DB` and the Ambience_Bus and the SFX_Bus to `DEFAULT_BUS_DB`.
4. THE Agent SHALL leave `game/lost_souls/audio/audio_manager.gd` and every other file under `game/lost_souls/` and `game/addons/` unchanged.
5. WHEN the existing audio, stalker, quirk-panel and Day 1 tests run with the Bus_Layout present, THE tests SHALL pass without an edit.

### Requirement 4: Tests

**User Story:** As a maintainer, I want automated tests for the layout, so that a later edit cannot bring the loop back.

#### Acceptance Criteria

1. THE Layout_Test SHALL check that the Bus_Layout file exists and loads as an `AudioBusLayout`.
2. THE Layout_Test SHALL check the live AudioServer for the bus names, bus order, sends, volumes and the empty Master_Bus send of Requirement 2.
3. THE Layout_Test SHALL apply the loaded Bus_Layout to the AudioServer and check the same facts without calling the Fallback.
4. THE Layout_Test SHALL check that the Bus_Layout holds no effect on any bus.
5. THE Layout_Test SHALL use static typing on every variable and function and SHALL declare at most 20 public methods.
6. WHEN the Layout_Test runs, THE gdlint check SHALL report no error on `game/tests/test_audio_bus_layout.gd`.

### Requirement 5: Re-export and pack check

**User Story:** As a judge, I want the rebuilt page to contain the layout, so that the fix reaches the live build.

#### Acceptance Criteria

1. WHEN the Bus_Layout and the Layout_Test are committed, THE `export_web.ps1` script SHALL exit 0, the pack scan SHALL find no forbidden fragment, and every Size_Budget number of `web-export-and-addon-release` SHALL hold.
2. WHEN the re-export passes, THE Pack SHALL contain the string `default_bus_layout`.
3. WHEN the re-export passes, `build/web/` SHALL hold the same 10 file names as before.
4. IF the Pack does not contain `default_bus_layout`, THEN THE Agent SHALL stop and report instead of publishing.

### Requirement 6: Republish

**User Story:** As a judge, I want the live page replaced by the fixed build.

#### Acceptance Criteria

1. WHEN `git status --porcelain` prints nothing, THE Publish_Script SHALL add one commit on top of the `gh-pages` tip with the message `Publish web build from <new short hash>` and no `-dirty` suffix.
2. IF `git status --porcelain` prints only `.import` directories whose content is unchanged (stat noise), THEN THE Agent SHALL run `git add` on those directories first and re-check before publishing.
3. IF `git status --porcelain` still prints anything after criterion 2, THEN THE Agent SHALL stop and report instead of publishing.
4. WHEN the Agent pushes `gh-pages`, THE Agent SHALL first run `git fetch origin` and then push as a fast-forward with `git push origin gh-pages`.
5. IF `origin/gh-pages` is not an ancestor of the local `gh-pages`, THEN THE Agent SHALL stop, report both tips and wait for the User.
6. THE Agent SHALL NOT use `--force`, `--force-with-lease` or a refspec that starts with `+` in any push.

### Requirement 7: Documentation and honesty

**User Story:** As the User, I want the docs to say what is fixed and what is still unproven.

#### Acceptance Criteria

1. THE Web_Doc SHALL hold a status or known-issue row with the text "No sound on Web: runtime-created buses form a muted loop. Fixed by default_bus_layout.tres."
2. THE Web_Doc SHALL keep every audio cell of the Browser_Checklist at NOT VERIFIED until the User reports a result from real Chrome and Firefox.
3. THE Web_Doc SHALL record Claude's check as "scratch Web export of `14f8831`, Chromium: no loop, output peak about 0.5, ambience and stalker steps play, ambience still playing at 94 s", labelled as not a real-browser check.
4. THE Progress_Log SHALL hold an entry for this session with the cause, the fix, the Pack check result, the published source hash and the push result.
5. THE Agent SHALL NOT claim that sound works in any browser.

### Requirement 8: Scope and push

**User Story:** As the User, I want the change small and the push limited to what I authorised.

#### Acceptance Criteria

1. THE Agent SHALL work on `feature/web-audio-bus-layout`, created from `main`.
2. THE Agent SHALL add no addon, no MCP server, no dependency and no network call to the game.
3. WHEN the whole suite passes, THE Agent SHALL push `feature/web-audio-bus-layout` and `gh-pages` as normal fast-forwards, as the User authorised, and SHALL open no pull request.
4. THE Agent SHALL leave the User's browser checks (tasks 9 and 10 of `web-export-and-addon-release`) to the User.

## Out of Scope

- Any change to `audio_manager.gd`, a scene, a script, a shader or `project.godot`.
- Bus effects (the Web export does not support them; effects stay baked into the `.ogg` files).
- An audio-unlock overlay or `head_include` fallback (held in `docs/web-build.md`, applied only if the User approves).
- Enabling Pages, browser checks, the release tag and any pull request.

## Resolved Decisions

1. **Layout file at the project root, no `project.godot` line.** The setting `audio/buses/default_bus_layout` defaults to `res://default_bus_layout.tres`, and the project root is `game/` (`project.godot` lives there), so `game/default_bus_layout.tres` is found without an edit. Source: the Godot audio-bus documentation and project settings reference (Project Settings, Audio, Buses, Default Bus Layout). The Agent still confirms this at runtime in task 1.1 by loading the project headless and counting buses.
2. **Keep the Fallback.** `_ensure_buses()` skips existing buses, so it is a no-op with the layout and still protects a project run without the file. No script edit.
3. **Hand-written `.tres`, then verified.** The format is small and fixed, so the Agent writes it and proves it by a headless load, not by editing in the editor (which could add a `uid` or reorder keys).
4. **The test applies the layout instead of observing a pre-fallback state.** `AudioManager._ready()` calls the Fallback before any test runs, so a live check alone cannot tell whether the layout or the Fallback made the buses. The Layout_Test therefore also applies the loaded layout to the AudioServer and restores the previous one.
5. **Docs commit after the publish.** The export and publish run from the commit that holds the layout and tests. The docs commit follows, so `gh-pages` records the code commit as its source.
6. **Push authorised.** The User authorised pushing the feature branch and `gh-pages` as normal fast-forwards in this change. No pull request.

## Risks

1. **Existing tests that assume buses are absent at start.** Checked in `game/tests/`: `test_audio_smoke.gd` `test_buses_exist_without_duplicates_or_effects` expects the three buses to exist and compares the bus count before and after two Fallback calls, so it passes with or without the layout. `test_stalker_smoke.gd` and `test_quirk_panel_properties.gd` read bus volumes by name after the buses exist. No test removes a bus or asserts an absolute bus count. Handling: no existing test is edited; task 1.3 runs them to confirm.
2. **`AudioManager.reset()` and volume re-apply.** `reset()` sets Master to `DEFAULT_BUS_DB` and restores Ambience and SFX. The layout sets 0.0, equal to `DEFAULT_BUS_DB`, so nothing changes. Day 1 re-applies the Master volume from the quirk panel and that code is untouched.
3. **A bus layout applied by a test leaks into later tests.** Handling: the Layout_Test restores the saved layout in `after_test`.
4. **Hand-written format error.** A wrong key makes the engine ignore the file and fall back to the runtime path. Handling: task 1.1 loads the file headless and checks names, sends and the bus count; the Pack search in task 2.1 checks the file shipped.
5. **The fix is verified only in a scratch export.** Real Chrome and Firefox are not checked. Handling: audio stays NOT VERIFIED in the docs.
6. **Import stat noise blocks a clean tree.** Handling: Requirement 6.2 and 6.3.

## Requirements-to-Verification Map

| Requirement | Verification | Run by |
|---|---|---|
| 1.1 to 1.6 | `test_audio_bus_layout.gd` (file text and loaded resource) | Agent |
| 1.7, 1.8 | Headless load and bus count, task 1.1; `git diff --stat` shows no `project.godot` change | Agent |
| 2.1 to 2.4 | `test_audio_bus_layout.gd` (live AudioServer) | Agent |
| 2.5, 2.6 | `test_audio_bus_layout.gd` (apply and restore) | Agent |
| 3.1 to 3.3, 3.5 | `test_audio_smoke.gd` and the whole suite | Agent |
| 3.4, 8.2 | `git diff --stat main` lists only the allowed files | Agent |
| 4.1 to 4.6 | Layout_Test run and gdlint | Agent |
| 5.1 to 5.4 | `export_web.ps1` exit code, a pack search for `default_bus_layout`, file name list | Agent |
| 6.1 to 6.6 | `git status --porcelain`, `publish_web.ps1`, `git log gh-pages`, `git fetch`, `git merge-base --is-ancestor` | Agent |
| 7.1 to 7.5 | Review of `docs/web-build.md` and `docs/progress.md` | Agent |
| 8.1, 8.3 | `git branch --show-current`, push output | Agent |
| 8.4 | Sound in real Chrome and Firefox | User |
