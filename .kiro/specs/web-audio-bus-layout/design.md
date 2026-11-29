# Design Document

## Overview

The web build is silent because `AudioManager._ensure_buses()` adds the Ambience and SFX buses at runtime. In the Web export Godot connects the Master output back into the new buses, the Web Audio graph gets a loop, and Chromium mutes it. The fix is a data file, `game/default_bus_layout.tres`, that declares the same two buses so the engine creates them at startup. The runtime creation path then never runs in the browser.

Key design decisions:

- **One new data file, one new test file.** No script, scene or `project.godot` edit. This keeps the blast radius to the audio graph.
- **`_ensure_buses()` stays.** It skips existing buses, so it is a no-op with the layout and a safety net without it.
- **The layout is written by hand and verified by a headless load.** The editor could add a `uid` or reorder keys.
- **The test applies the layout itself.** `AudioManager._ready()` runs the fallback before any test, so only an applied layout proves the file alone creates the buses.

Sources: Godot audio buses ([docs](https://docs.godotengine.org/en/4.4/tutorials/audio/audio_buses.html)) and the Project Settings entry Audio, Buses, Default Bus Layout, whose default is `res://default_bus_layout.tres` (content paraphrased from the project settings reference and a [Godot skill summary](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/main/skills/godot/godot-audio/SKILL.md)).

### Facts checked before writing

- `game/project.godot` has an `AudioManager` autoload line and no `audio/buses/default_bus_layout` key, so the default path applies. `project.godot` sits in `game/`, which is the `res://` root, so the file goes to `game/default_bus_layout.tres`. **No `project.godot` line is needed.**
- `audio_manager.gd`: `_ready()` and `start()` both call `_ensure_buses()`; the function skips a bus whose index is not -1 and otherwise calls `add_bus()`, `set_bus_name()` and `set_bus_send(index, BUS_MASTER)`. `reset()` sets Master to `DEFAULT_BUS_DB` and `_restore_buses()` sets Ambience and SFX to `DEFAULT_BUS_DB` (0.0).
- Existing tests: no test calls `remove_bus`, none asserts an absolute bus count. `test_buses_exist_without_duplicates_or_effects` compares the count before and after two fallback calls.

## Architecture

```mermaid
flowchart TD
    A[Engine start] --> B{default_bus_layout.tres loaded?}
    B -- yes --> C[Master, Ambience, SFX exist; sends set from the file]
    B -- no --> D[Master only]
    C --> E[AudioManager._ready: _ensure_buses skips both buses]
    D --> F[AudioManager._ready: _ensure_buses adds both at runtime]
    E --> G[Web: no loop, sound plays]
    F --> H[Web: loop, muted]
```

Before: only the right-hand path exists. After: the left-hand path is taken whenever the file is in the pack.

## Components and Interfaces

### `game/default_bus_layout.tres` (new)

Exact content (Godot 4.7 text format; keys per bus: name, solo, mute, bypass_fx, volume_db, send; Master is bus 0 and is implicit, so it is not written):

```
[gd_resource type="AudioBusLayout" format=3]

[resource]
bus/1/name = &"Ambience"
bus/1/solo = false
bus/1/mute = false
bus/1/bypass_fx = false
bus/1/volume_db = 0.0
bus/1/send = &"Master"
bus/2/name = &"SFX"
bus/2/solo = false
bus/2/mute = false
bus/2/bypass_fx = false
bus/2/volume_db = 0.0
bus/2/send = &"Master"
```

Master is not declared, so it keeps the engine default: volume 0.0 and no send. The file holds no `bus/N/effect/` key.

### `game/tests/test_audio_bus_layout.gd` (new)

```gdscript
# gdlint: ignore=max-public-methods
# Feature: web-audio-bus-layout
extends GdUnitTestSuite

const LAYOUT_PATH: String = "res://default_bus_layout.tres"
const BUS_NAMES: Array[StringName] = [&"Master", &"Ambience", &"SFX"]

var _saved: AudioBusLayout

func before_test() -> void:
	_saved = AudioServer.generate_bus_layout()

func after_test() -> void:
	AudioServer.set_bus_layout(_saved)

func _load_layout() -> AudioBusLayout: ...
func _check_buses() -> void: ...   # names, order, sends, volumes, effect count 0

func test_layout_file_exists_and_loads() -> void: ...
func test_layout_text_declares_both_buses_and_no_effect() -> void: ...
func test_live_buses_match_before_start() -> void: ...
func test_master_has_no_send() -> void: ...
func test_applied_layout_gives_three_buses_without_fallback() -> void: ...
func test_fallback_keeps_bus_count_after_layout() -> void: ...
func test_layout_restored_after_apply() -> void: ...
```

Seven public test methods, under the limit of 20. Each helper stays under 40 lines. `_check_buses()` asserts: `AudioServer.bus_count == 3`; names at indexes 0, 1, 2; `AudioServer.get_bus_send(1) == &"Master"` and the same for 2; `AudioServer.get_bus_send(0) == &""`; `get_bus_volume_db(i) == 0.0` for all three; `get_bus_effect_count(i) == 0`. The text test reads `LAYOUT_PATH` with `FileAccess` and checks the header and the two `name` and `send` lines, so it does not depend on any engine getter.

The apply test calls `AudioServer.set_bus_layout(_load_layout())` and then `_check_buses()`. `AudioServer.set_bus_layout` replaces all buses, so the result comes from the file alone, with no fallback call.

### Verification script for task 1.1 (temporary, not committed)

A throwaway headless script run with `--headless --path game --script <temp file>` loads the file, applies it with `AudioServer.set_bus_layout()`, prints the bus count, names and sends, and quits. Its output is quoted in `docs/progress.md`. The script is deleted afterwards.

### Export and publish (no code change)

`tools/export_web.ps1` already exports `game/` with the Web preset. A search of the Pack for the ASCII bytes `default_bus_layout` proves the file shipped (the resource path stays readable in the pack directory). `tools/publish_web.ps1` already needs a clean tree.

## Data Models

The Bus_Layout holds three buses.

| Index | Name | Send | `volume_db` | Source |
|---|---|---|---|---|
| 0 | `Master` | none | 0.0 | engine default |
| 1 | `Ambience` | `Master` | 0.0 | `bus/1/*` |
| 2 | `SFX` | `Master` | 0.0 | `bus/2/*` |

The index order matches what the fallback produces on a Master-only start, so scene and test code that looks buses up by name sees no difference.

## Error Handling

| Situation | Behaviour |
|---|---|
| Layout file missing or unreadable at startup | The engine keeps Master only and the fallback creates the two buses, as before the fix. The Layout_Test file test fails, so the loss is visible. |
| Layout loads but names or sends are wrong | `_check_buses()` fails with the differing value. |
| Hand-written file rejected by a headless load | Task 1.1 stops and reports (Requirement 1.8). |
| Pack lacks `default_bus_layout` | Task 2.1 stops before publishing (Requirement 5.4). |
| Import stat noise in `git status` | Add the unchanged `.import` directories, re-check; stop if the tree is still dirty (Requirement 6.2, 6.3). |
| `origin/gh-pages` is not an ancestor | Stop and report both tips (Requirement 6.5). |
| A test leaves a changed layout | `after_test` restores the saved layout. |

## Testing Strategy

Property-based testing does not apply. The change is a static data file plus checks of engine state. No input varies, so 100 iterations would find nothing that 3 do not. The Correctness Properties section is therefore omitted.

- **Unit tests (gdUnit4):** the seven example tests above.
- **Regression:** `test_audio_smoke.gd` and the whole suite run with the layout present and without an edit. Risk handling for the existing tests is listed in Requirements, Risks 1 to 3.
- **Headless load check** (task 1.1): proves the hand-written file parses and yields three buses.
- **Pack search** (task 2.1): proves the file is in the web build.
- **Not tested here:** actual sound in a browser. Claude's scratch export (Chromium, `14f8831`) showed no loop and an output peak of about 0.5, which is not a real-browser result. The User checks Chrome and Firefox.

Lint: `gdlint game/tests/test_audio_bus_layout.gd` with the project's existing gdlint setup.
