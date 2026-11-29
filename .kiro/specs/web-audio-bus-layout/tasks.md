# Implementation Plan: web-audio-bus-layout

## Overview

This plan fixes the silent web build. It adds `game/default_bus_layout.tres` so the Ambience and SFX buses exist at startup, adds one test file, re-exports, republishes `gh-pages` and updates two docs. It changes no script, scene or `project.godot`.

**Implementation language:** GDScript for the test, PowerShell 5.1-compatible for the existing `tools/` scripts (no language question needed).

**Branch:** `feature/web-audio-bus-layout`, created from `main`. The Agent also maintains the local `gh-pages` branch through `tools/publish_web.ps1`. The User authorised pushing the feature branch and `gh-pages` as normal fast-forwards (task 2.4). No pull request. No force push.

**Every optional-looking step is required.** No task carries a `*` marker.

## Tasks

- [x] 1. Add the bus layout and its tests
  - [x] 1.1 Add `game/default_bus_layout.tres`
    - Write the exact text from the design (header `[gd_resource type="AudioBusLayout" format=3]`, then `[resource]`, then `bus/1/*` for `Ambience` and `bus/2/*` for `SFX`, each with `solo`, `mute`, `bypass_fx` false, `volume_db = 0.0`, `send = &"Master"`) by hand. Do not use the editor.
    - Confirm `game/project.godot` has no `audio/buses/default_bus_layout` line and add none.
    - Verify with a temporary headless script (`--headless --path game --script <temp>`): `load()` returns an `AudioBusLayout`; after `AudioServer.set_bus_layout()` the bus count is 3, names are Master, Ambience, SFX, sends of buses 1 and 2 are `Master`, Master send is empty. Quote the output in the final report, then delete the temp script.
    - If the load fails or the count is not 3, stop and report.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8_

  - [x] 1.2 Write `game/tests/test_audio_bus_layout.gd`
    - Seven tests and the helpers from the design: file exists and loads, file text, live buses, Master send empty, applied layout without fallback, fallback keeps the count, layout restored after apply. Save the layout in `before_test` and restore it in `after_test`.
    - Static typing on every variable and function, at most 20 public methods, functions under 40 lines, tag the file with `# Feature: web-audio-bus-layout`.
    - Run `gdlint game/tests/test_audio_bus_layout.gd` and fix every error.
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 3.1, 3.2, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6_

  - [x] 1.3 Run the audio tests and the whole suite
    - Run `test_audio_bus_layout.gd`, then `test_audio_smoke.gd`, `test_stalker_smoke.gd`, `test_quirk_panel_properties.gd`, then the whole gdUnit4 suite. Edit no existing test.
    - Run `git diff --stat main` and confirm the only changes are `game/default_bus_layout.tres`, `game/tests/test_audio_bus_layout.gd` and the spec files.
    - Commit the layout and the test as one focused commit on `feature/web-audio-bus-layout`.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 8.1, 8.2_

- [ ] 2. Re-export, publish and document
  - [~] 2.1 Re-export the web build and scan the pack
    - Run `tools/export_web.ps1`; expect exit 0, no forbidden fragment, every size budget number holding and the same 10 file names in `build/web/`.
    - Search `build/web/index.pck` for the ASCII text `default_bus_layout` (for example with `Select-String -Path ... -Pattern default_bus_layout -SimpleMatch -Encoding ascii` or a byte scan). If it is absent, stop and report; do not publish.
    - Record the measured `index.pck` size.
    - _Requirements: 5.1, 5.2, 5.3, 5.4_

  - [~] 2.2 Republish `gh-pages` from a clean tree
    - Run `git status --porcelain`. If it lists only `.import` directories with unchanged content, run `git add` on those directories and re-check. If it is still not empty, stop and report.
    - Run `tools/publish_web.ps1` and confirm one new commit on top of the `gh-pages` tip with the message `Publish web build from <new short hash>` and no `-dirty` suffix.
    - _Requirements: 6.1, 6.2, 6.3_

  - [~] 2.3 Update the docs
    - `docs/web-build.md`: add the status or known-issue row "No sound on Web: runtime-created buses form a muted loop. Fixed by default_bus_layout.tres." Record Claude's scratch check (Chromium, `14f8831`: no loop, peak about 0.5, ambience and stalker steps play, ambience still playing at 94 s) labelled as not a real-browser check. Keep every audio cell NOT VERIFIED.
    - `docs/progress.md`: add the session entry with cause, fix, pack search result, published source hash, test counts and the push result (fill the push line in task 2.4). Add the next step: the User checks sound in real Chrome and Firefox (tasks 9 and 10 of `web-export-and-addon-release`).
    - Commit the docs as one commit. State nowhere that sound works in a browser.
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5_

  - [~] 2.4 Run the whole suite, then push
    - Run the whole suite and confirm it passes.
    - Run `git fetch origin`. For `gh-pages`: if `origin/gh-pages` is an ancestor of the local branch (`git merge-base --is-ancestor`), run `git push origin gh-pages`; if it is not, stop and report both tips.
    - Run `git push origin feature/web-audio-bus-layout` as a normal push. Use no `--force`, no `--force-with-lease`, no `+` refspec. Open no pull request.
    - Add the push result to the `docs/progress.md` entry and commit it (push the feature branch again if that commit is made after the push, as a normal push).
    - _Requirements: 6.4, 6.5, 6.6, 8.3, 8.4_

## Notes

- **The `gh-pages` source hash is the code commit** (layout and test). The docs commit follows it, so the published source hash is one or two commits behind the branch tip. That is expected (Resolved Decision 5).
- **Risk list for existing tests** is in Requirements, Risks 1 to 3: no existing test assumes the buses are absent at start, and none asserts an absolute bus count, so none is edited.
- **Not in this spec:** the User's checks in real Chrome and Firefox (tasks 9 and 10 of `web-export-and-addon-release`), enabling Pages and the release tag.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1"] },
    { "id": 1, "tasks": ["1.2"] },
    { "id": 2, "tasks": ["1.3"] },
    { "id": 3, "tasks": ["2.1"] },
    { "id": 4, "tasks": ["2.2"] },
    { "id": 5, "tasks": ["2.3"] },
    { "id": 6, "tasks": ["2.4"] }
  ]
}
```
