# Design Document

## Overview

This design turns the finished game and addon into two releasable things without touching the game itself.

- **Web export.** A committed `Web` preset (single-threaded), one PowerShell script that imports, exports,
  checks size and pack contents, and zips, and one document (`docs/web-build.md`) that carries the
  template gate, the shader review, the browser checklist and the fallback list. The Agent builds and
  checks everything a shell can check. The browser results belong to the User.
- **Addon release.** Release files (`LICENSE`, `CHANGELOG.md`, README, version 1.0.0), one new addon
  script (`PS1Globals`) so the addon works when copied into a project that has no `[shader_globals]`, a
  boundary test, a packaging script, and a smoke script that proves the zip works in an empty project.

### Key design decisions

| Decision | Choice | Why |
|---|---|---|
| Export preset in git | Commit `game/export_presets.cfg` | Reproducible from a clean clone; the Web preset holds no secret. |
| Output folder | `build/web/` (ignored) | `build/` is already in `.gitignore`; a 30 MB wasm in history is permanent. |
| Host recommendation | GitHub Pages first, itch.io second | Top-level page, so no iframe pointer-lock policy; stable URL. |
| Scripts | PowerShell in root `tools/` | Windows is the working platform; outside `game/` so Godot neither imports nor exports them. |
| Drop-in globals | `PS1Globals` + `plugin._enable_plugin()` | The addon shaders need 12 globals that only `project.godot` defines today. |
| Boundary check | gdUnit4 test + zip entry check | Runs with the normal suite; the smoke project is the strong proof. |
| Demo | Keep existing `demo/`, add none | Already 12 KB and works; a new demo is new scope. |
| Browser fixes | Documented fallbacks, applied only with approval | The Agent cannot see a browser; guessing changes would risk the look. |

### Facts checked before writing

- The Web preset needs the template file `web_nothreads_release.zip` when `thread_support` and
  `extensions_support` are off. The Godot documentation says single-threaded exports exist since Godot 4.3
  and do not need the cross-origin headers that threaded exports need
  ([Godot web export docs](https://docs.godotengine.org/en/4.5/tutorials/export/exporting_for_web.html)).
  The exact option names are checked against the 4.7.2 documentation when the preset is written (task 1.2),
  and by the User opening `Project > Export` once (task 3).
- A forum thread on itch.io web builds also says that Thread Support must be off for a build that "just
  works everywhere", and that the itch.io SharedArrayBuffer option breaks some embeds
  ([Godot forum](https://forum.godotengine.org/t/exporting-godot-4-games-to-itch-as-web-builds-no-threads-mouse-capture-and-other-gotchas/147630)).
- The documentation states that the exported file names must stay the same as the file named at export
  time, so renaming `index.html` after export is not allowed.
- Content was rephrased for compliance with licensing restrictions.
- `game/project.godot` sets only `rendering_method="gl_compatibility"` and a `[shader_globals]` block;
  there is no `display/window` section.

## Architecture

### Pipeline

```mermaid
flowchart TD
    subgraph Agent["Agent (shell, headless Godot)"]
        P[export_presets.cfg] --> E[tools/export_web.ps1]
        E -->|gate check| G{Templates for 4.7.2.stable present?}
        G -- no --> STOP[Exit non-zero, print gate instructions]
        G -- yes --> I[godot --headless --import]
        I --> X[godot --headless --export-release Web]
        X --> C[Checks: files, pack scan, size budget]
        C --> W[build/web + Itch_Zip]
        A[addons/ps1_resurrect] --> PK[tools/package_addon.ps1]
        PK --> AZ[build/ps1_resurrect-1.0.0.zip]
        AZ --> SM[tools/addon_smoke.ps1: temp project]
    end
    subgraph User["User (browser, accounts, repo settings)"]
        TG[Install 4.7.2 templates] --> G
        W --> SRV[python -m http.server 8080]
        SRV --> BC[Browser_Checklist in Chrome and Firefox]
        BC --> RES[Report results]
        W --> UP[Upload to Pages or itch.io]
        UP --> LINK[Play link in README]
    end
    RES --> LOG[docs/progress.md: NOT VERIFIED until reported]
```

### Responsibility split

| Step | Agent | User |
|---|---|---|
| Write preset, scripts, docs, tests | yes | review |
| Install export templates (gate) | prints instructions | yes |
| Headless import and export | yes, after the gate | no |
| Size and pack checks, zip | yes | no |
| Run in a browser, read fps and console | no | yes |
| Upload, enable Pages, set repo public | no | yes |
| Copyright holder, host, stretch mode | asks | answers |
| Addon zip, smoke test (headless) | yes | no |
| Windowed smoke test | yes if a GPU session exists | otherwise yes |

### Runtime behaviour in the browser (existing code, unchanged)

```mermaid
sequenceDiagram
    participant U as Player
    participant B as Browser
    participant G as day1_scene.gd _input
    U->>B: first click on canvas
    B->>G: InputEventMouseButton (user gesture)
    G->>B: Input.mouse_mode = CAPTURED (pointer lock request)
    B-->>U: pointer locked, audio context resumes on the gesture
    U->>B: Tab
    B->>G: ps1_toggle_panel
    G->>G: _toggle_quirk_panel, set_input_as_handled
    U->>B: Esc
    B-->>U: browser releases pointer lock
    U->>B: click again
    B->>G: click while not captured, capture again
```

`day1_scene.gd` captures the mouse only on a mouse-button press (`_handle_capture`), which is a user
gesture, so the web pointer-lock rule is already met. Closing the panel does not capture again by design.
The one thing the code cannot control is whether the browser moves focus on Tab; that is checked by hand.

## Components and Interfaces

### `game/export_presets.cfg` (new, committed)

```ini
[preset.0]

name="Web"
platform="Web"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter="tests/*, addons/gdUnit4/*, reports/*, addons/ps1_resurrect/demo/*, *.md"
export_path="../build/web/index.html"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/export_icon=true
html/custom_html_shell=""
html/head_include=""
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=false
progressive_web_app/enabled=false
```

Notes for the implementer:
- Option names and `script_export_mode` come from the Godot 4.7.2 export plugin; task 1.2 checks them
  against the documentation and against what the editor would write, and keeps only options that exist.
  Unknown keys are ignored by Godot, so a wrong name is silent. The User's editor check (task 3) catches it.
- `exclude_filter` entries are glob patterns relative to `res://`. `*.md` removes the addon README and the
  `CREDITS.md` files from the pack. Credits stay in the repository and on the page.
- `html/head_include` stays empty. The Tab fallback (Requirement 7.5) would fill it, only with approval.
- `encrypt_pck=false` and no encryption key: nothing secret is stored in the file.

### `tools/export_web.ps1`

Parameters: `-Godot <path>` (default `$env:GODOT_PATH`), `-SkipZip`. Steps, each a small function (under
40 lines):

1. `Resolve-Godot`: fail if the path is empty or missing. Run `--version`; require the prefix
   `4.7.2.stable`.
2. `Test-Templates`: path `Join-Path $env:APPDATA 'Godot\export_templates\4.7.2.stable\web_nothreads_release.zip'`.
   If missing, list the version folders found under `export_templates`, print the gate text (below), exit 2.
3. `Clear-WebOutput`: resolve `build/web` against the repository root, assert the resolved path ends in
   `build\web` and sits under the repo, then delete its contents.
4. `Invoke-Godot`: run `--headless --path game --import`, then
   `--headless --path game --export-release "Web" ../build/web/index.html`. Capture output to a log under
   `build/`. On a non-zero exit, print the last 40 lines and exit 3.
5. `Test-Output`: require `index.html`, `index.js`, `index.wasm`, `index.pck`.
6. `Test-PackContents`: read `index.pck` bytes, decode as Latin-1, fail on `gdUnit4`, `res://tests`,
   `reports/`, `ps1_resurrect/demo`. (The pack directory stores paths as plain text when the pack is not
   encrypted.)
7. `Measure-Budget`: print a table of file sizes in MB, the total, the `index.pck` size and the zip size;
   fail over 50, 8 and 25 MB.
8. `New-ItchZip`: use `System.IO.Compression.ZipFile` and add entries by hand with names built from the
   relative path with `/` separators (Compress-Archive in Windows PowerShell 5.1 writes backslashes). Skip
   `.nojekyll`. Write `build/atlantis-lost-souls-web.zip`.
9. Write `.nojekyll` into `build/web/`.

Gate text printed by step 2:

```
Godot 4.7.2 web export templates are not installed. The Agent does not install them.
Do this once, in the Godot 4.7.2 editor:
  Editor > Manage Export Templates > Download and Install
  (or: Install From File, using Godot_v4.7.2-stable_export_templates.tpz
   from the official Godot 4.7.2 release page)
Then check the download against the checksum listed for it in SHA512-SUMS.txt
on the same release page.
Expected file: %APPDATA%\Godot\export_templates\4.7.2.stable\web_nothreads_release.zip
After installing, run this script again.
```

Exit codes: 0 ok, 1 usage or missing Godot, 2 template gate, 3 export failure, 4 file check, 5 pack scan,
6 size budget.

### `tools/package_addon.ps1`

1. Read `version` from `game/addons/ps1_resurrect/plugin.cfg` with a regex.
2. Refuse when `LICENSE` contains `<YOUR NAME>` unless `-AllowPlaceholder`.
3. Collect files under `game/addons/ps1_resurrect/`, skipping nothing inside the folder (the folder holds
   only addon files, and the Boundary_Test guards its content).
4. Zip entries are named `addons/ps1_resurrect/<relative path with />`, written with
   `System.IO.Compression`.
5. Verify the entry list: every name starts with `addons/ps1_resurrect/`, none contains `lost_souls`,
   `tests/`, `gdUnit4`, `reports`, `.godot/`.
6. Print the entry count, the size and the SHA-256 (`Get-FileHash`).

### `tools/addon_smoke.ps1` and `tools/addon_smoke/smoke_check.gd`

```mermaid
flowchart LR
    S[start] --> Z[run package_addon.ps1]
    Z --> T[new temp folder under GetTempPath]
    T --> W[write minimal project.godot]
    W --> U[unzip Addon_Zip into temp]
    U --> I[godot --headless --path temp --import]
    I --> R[godot --headless --path temp --script smoke_check.gd register]
    R --> V[godot --headless --path temp --script smoke_check.gd verify]
    V --> WIN{-Windowed?}
    WIN -- yes --> GL[godot --path temp --rendering-driver opengl3 --quit-after 60, scan output]
    WIN -- no --> CL[cleanup]
    GL --> CL
    CL --> OUT[print result and the headless caveat]
```

The minimal `project.godot` the script writes:

```ini
config_version=5

[application]
config/name="PS1 Addon Smoke"
config/features=PackedStringArray("4.7", "GL Compatibility")
run/main_scene="res://smoke_scene.tscn"

[rendering]
renderer/rendering_method="gl_compatibility"
```

`smoke_check.gd` is copied into the temp project with a small `smoke_scene.tscn` (a `PS1Viewport` with one
`MeshInstance3D` using the addon's `ps1_surface.gdshader`, used only by the windowed pass).

- **register** mode: `PS1Globals.register_missing()` then `ProjectSettings.save()`. Prints
  `REGISTERED <n>`; requires `n == 12` on a project with no globals.
- **verify** mode: loads `PS1Viewport` from `res://addons/ps1_resurrect/nodes/ps1_viewport.tscn`, adds it to
  the tree, creates `PS1Settings`, calls `apply_to(viewport)`, loads both demo scenes and the four shaders,
  frees everything, prints `SMOKE_OK`, quits with code 0. Any failure prints `SMOKE_FAIL <reason>` and quits
  with code 1.

The script removes the temp folder in a `finally` block, resolves it with `[IO.Path]::GetFullPath` and
refuses to delete a path that does not start with `[IO.Path]::GetTempPath()`.

### `game/addons/ps1_resurrect/ps1_globals.gd` (new)

```gdscript
class_name PS1Globals
extends RefCounted
## The 12 shader globals the PS1 shaders read. Mirrors the [shader_globals] block of a project that
## uses the addon. register_missing() makes a fresh project work after the plugin is enabled.

const SETTING_PREFIX: String = "shader_globals/"

## Each entry: name, type (bool, vec2, color, float) and the default value.
const DEFS: Array = [
	{"name": "ps1_snap_enabled", "type": "bool", "value": true},
	{"name": "ps1_snap_resolution", "type": "vec2", "value": Vector2(320, 240)},
	{"name": "ps1_affine_enabled", "type": "bool", "value": true},
	{"name": "ps1_fog_enabled", "type": "bool", "value": true},
	{"name": "ps1_fog_color", "type": "color", "value": Color(0.03, 0.035, 0.04, 1)},
	{"name": "ps1_fog_near", "type": "float", "value": 2.0},
	{"name": "ps1_fog_far", "type": "float", "value": 15.0},
	{"name": "ps1_post_enabled", "type": "bool", "value": true},
	{"name": "ps1_quant_enabled", "type": "bool", "value": true},
	{"name": "ps1_quant_levels", "type": "float", "value": 32.0},
	{"name": "ps1_dither_enabled", "type": "bool", "value": true},
	{"name": "ps1_dither_strength", "type": "float", "value": 0.032258064516129},
]


## Pure. The definitions whose name is not in existing, in DEFS order.
static func missing(existing: PackedStringArray) -> Array:
	var out: Array = []
	for def: Dictionary in DEFS:
		if not existing.has(str(def["name"])):
			out.append(def)
	return out


## Pure. Maps the setting type string to the RenderingServer enum.
static func server_type(type_name: String) -> int:
	match type_name:
		"bool":
			return RenderingServer.GLOBAL_VAR_TYPE_BOOL
		"vec2":
			return RenderingServer.GLOBAL_VAR_TYPE_VEC2
		"color":
			return RenderingServer.GLOBAL_VAR_TYPE_COLOR
		_:
			return RenderingServer.GLOBAL_VAR_TYPE_FLOAT


## Editor and tools only. Adds every missing global to the project settings and to the running
## RenderingServer, and returns how many were added. Never overwrites an existing value.
static func register_missing() -> int:
	var existing: PackedStringArray = PackedStringArray()
	for def: Dictionary in DEFS:
		if ProjectSettings.has_setting(SETTING_PREFIX + str(def["name"])):
			existing.append(str(def["name"]))
	var added: Array = missing(existing)
	for def: Dictionary in added:
		var key: String = SETTING_PREFIX + str(def["name"])
		ProjectSettings.set_setting(key, {"type": def["type"], "value": def["value"]})
		RenderingServer.global_shader_parameter_add(
			StringName(def["name"]), server_type(str(def["type"])), def["value"]
		)
	return added.size()
```

Notes: `DEFS` is the single source for the addon; `PS1Settings` defaults already mirror the same numbers
(`dither_strength = 1.0 / 31.0` is the same value as `0.032258064516129`). The parity test compares
`DEFS` against the `[shader_globals]` block of `game/project.godot` and against a fresh `PS1Settings`.
`RenderingServer.global_shader_parameter_add` raises an error if the name already exists in the server;
`register_missing` only calls it for names missing from `ProjectSettings`. In the headless smoke the server
has no entry yet, so the call is safe; in the editor, a global that exists in the server but not in the
settings is not expected. If task 5.2 finds that the call errors in some state, the function wraps it with
a `ProjectSettings`-only path and the README says to restart the editor.

### `game/addons/ps1_resurrect/plugin.gd` (edited)

```gdscript
@tool
extends EditorPlugin
## PS1 Resurrect editor plugin. Enabling it registers the shader globals the PS1 shaders need.


func _enable_plugin() -> void:
	var added: int = PS1Globals.register_missing()
	if added > 0:
		ProjectSettings.save()
		print("PS1 Resurrect: registered %d shader globals." % added)


func _disable_plugin() -> void:
	# The globals stay: user materials may still read them. See the README.
	pass
```

The empty `_enter_tree` and `_exit_tree` stubs are removed. `_enable_plugin` runs when the User turns the
plugin on, not on every editor start. A project that already has the block (this game) adds nothing.

### Addon release files

| File | Content |
|---|---|
| `plugin.cfg` | `version="1.0.0"`; description "Drop-in Godot 4 addon that recreates the PlayStation 1 GPU: vertex jitter, affine texture warping, Gouraud lighting, blocky textures, 15-bit colour banding, dithering, low resolution and depth cueing."; author unchanged until Open Question 1 |
| `LICENSE` | MIT, holder from the User |
| `CHANGELOG.md` | Keep a Changelog; `[1.0.0] - <system date>` |
| `README.md` | Rewritten in the section order of Requirement 13, UTF-8 without BOM |

README quirk table (field names and ranges from `ps1_settings.gd`):

| Quirk | Field | Hardware cause |
|---|---|---|
| Vertex jitter | `snap_enabled`, `snap_resolution` (1 to 4096) | GTE fixed-point math with no subpixel precision |
| Texture warping | `affine_enabled` | No perspective correction (affine mapping) |
| Gouraud lighting | shader choice `ps1_surface.gdshader` | Lighting calculated per vertex |
| Blocky textures | material sampler `filter_nearest` | No texture filtering or mipmaps |
| Colour banding | `quant_enabled`, `quant_levels` (2 to 256) | 15-bit colour, 5 bits per channel |
| Dithering | `dither_enabled`, `dither_strength` (0 to 1) | Ordered dither hid the banding |
| Low resolution | `internal_resolution` (1 to 4096 per axis), `post_enabled` | Common output was 320x240 |
| Depth cueing | `fog_enabled`, `fog_color`, `fog_near`, `fog_far` | GTE faded colours toward a far colour |

Screenshots placeholder list (names only, no embedded images):
`docs/img/jitter_on_off.png` (test cube, key 1), `affine_on_off.png` (floor, key 2), `fog_on_off.png`
(key 3), `post_on_off.png` (key 4), `quant_banding.png` (key 5), `dither_on_off.png` (key 6),
`panel.png` (the Day 1 quirk panel), `inspector_ps1settings.png` (the resource in the inspector).

### Tests (gdUnit4, under `game/tests/`)

| File | Covers | Kind |
|---|---|---|
| `test_web_export_config.gd` | Requirements 1.1 to 1.5, 1.7, 6.1 | Example, parses the two config files with `ConfigFile` |
| `test_web_safety_scan.gd` | Requirement 21.1 | Example, scans source text |
| `test_ps1_globals.gd` | Requirements 12.1, 12.2, 12.7 | Property and example |
| `test_addon_boundary.gd` | Requirements 14, 17.4 | Property (matcher) and example (scan) |
| `test_addon_release_files.gd` | Requirements 11.1, 11.4, 13 | Example, reads `plugin.cfg`, `CHANGELOG.md`, `README.md` |
| `test_credits_coverage.gd` | Requirement 18.4 | Example, folder against `CREDITS.md` |

All six are pure file-reading tests, so they run headless and do not need a scene.

## Data Models

### Preset keys the test asserts

| Key | Value |
|---|---|
| `preset.0/name` | `Web` |
| `preset.0/platform` | `Web` |
| `preset.0/export_path` | `../build/web/index.html` |
| `preset.0/export_filter` | `all_resources` |
| `preset.0/exclude_filter` | contains `tests/*`, `addons/gdUnit4/*`, `reports/*`, `addons/ps1_resurrect/demo/*`, `*.md` |
| `preset.0.options/variant/thread_support` | `false` |
| `preset.0.options/variant/extensions_support` | `false` |
| `preset.0.options/html/canvas_resize_policy` | `2` |
| `preset.0.options/html/head_include` | empty |
| `preset.0.options/html/custom_html_shell` | empty |
| `preset.0.options/progressive_web_app/enabled` | `false` |
| `preset.0/encrypt_pck` | `false` |

### Size budget

| Item | Limit | Source of the real number |
|---|---|---|
| `build/web/` total | 50 MB | `export_web.ps1` table |
| `index.pck` | 8 MB | same |
| Itch_Zip | 25 MB | same |

### Zip layouts

```
build/atlantis-lost-souls-web.zip         build/ps1_resurrect-1.0.0.zip
  index.html                                addons/ps1_resurrect/plugin.cfg
  index.js                                  addons/ps1_resurrect/plugin.gd
  index.wasm                                addons/ps1_resurrect/ps1_globals.gd
  index.pck                                 addons/ps1_resurrect/ps1_settings.gd
  index.png, icons, worklets                addons/ps1_resurrect/ps1_math.gd
                                            addons/ps1_resurrect/nodes/...
                                            addons/ps1_resurrect/shaders/...
                                            addons/ps1_resurrect/demo/...
                                            addons/ps1_resurrect/README.md, LICENSE, CHANGELOG.md
```

### Shader review table (content of the Web_Doc)

| Feature | File | Why it needs a look in WebGL2 | Status |
|---|---|---|---|
| `global uniform bool/vec2/vec4/float` | all PS1 shaders | Global uniforms live in a uniform buffer; types must match the project definitions | Reviewed by reading |
| Clip-space snap `floor(clip.xy / clip.w * half_res + 0.5)` | surface, ship surface | Needs high float precision in the vertex stage; the Compatibility vertex stage uses high precision | Reviewed by reading |
| `varying flat int face` | ship surface | Integer varyings need the `flat` qualifier, which GLSL ES 3.00 allows | Reviewed by reading |
| `const int BAYER[16]` indexed by a run-time value | post | GLSL ES 3.00 allows run-time indexing of constant arrays | Reviewed by reading |
| `filter_nearest, repeat_enable` samplers | all | Hints are supported in Compatibility; textures need no mipmaps | Reviewed by reading |
| `ViewportTexture` bound in code | `PS1Viewport` | Set through `set_shader_parameter` at `_ready`; no scene-saved binding | Reviewed by reading |
| No `hint_screen_texture` | all | Not used, so the Compatibility screen-copy cost does not apply | Reviewed by reading |
| `vertex_lighting` with many lights | surface, ship surface | Compatibility draws at most 8 lights per mesh; the level already respects this | Reviewed by reading |
| `discard` under `alpha_cutout` | surface | Early-out is lost on some GPUs; the Game does not turn it on | Reviewed by reading |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

PBT applies to three pure pieces only: the missing-globals function, the parity of the definitions, and the
boundary matcher. The export preset, the scripts, the zips, the browser behaviour, the README and the
credits are configuration, infrastructure or documentation, so they use example and smoke tests (see the
Testing Strategy).

**Reflection.** The prework found three properties. The idempotence idea ("registering twice adds nothing the second time")
is the same statement as `missing(all names) == []`, so it is folded into Property 1. The `PS1Settings`
default parity is folded into Property 2, because both compare the same 12 entries. The boundary matcher
accepts-or-rejects per line, so the line-number rule is part of Property 3.

### Property 1: Missing globals are exactly the complement

*For any* subset of the 12 global names, optionally mixed with unrelated names, `PS1Globals.missing(subset)`
SHALL return exactly the definitions whose name is not in the subset, in `DEFS` order, so the names in the
subset that belong to `DEFS` plus the returned names are the 12 names without duplicates, and
`missing` of all 12 names is empty.

**Validates: Requirements 12.1, 12.3, 12.4, 12.7**

### Property 2: Definitions match the project and the settings defaults

*For any* entry in `PS1Globals.DEFS`, the `[shader_globals]` entry of `game/project.godot` with the same
name SHALL exist with the same type string and an equal value, and the matching default of a fresh
`PS1Settings` SHALL equal that value (`snap_resolution`, `fog_color`, `dither_strength` and the others),
and the count of `DEFS` entries SHALL equal the count of entries in the block.

**Validates: Requirements 12.1, 12.2**

### Property 3: The boundary matcher flags every forbidden token with its line

*For any* generated source text that contains none of the forbidden tokens (`res://lost_souls`,
`res://tests`, the whole words `GameState`, `AudioManager`, `Day1Scene`, `Player`, `Stalker`, `Flashlight`,
and any `res://` path outside `res://addons/ps1_resurrect/`), the matcher SHALL report no violation, and
*for any* such text with one forbidden token inserted on a chosen line, the matcher SHALL report a
violation whose line number is that line. A token that is only part of a longer word (for example
`PlayerLike` or `GameStateful`) SHALL NOT be reported.

**Validates: Requirements 14.1, 14.2, 14.3, 14.4**

## Error Handling

| Situation | Behaviour |
|---|---|
| Godot binary not found | `export_web.ps1`, `package_addon.ps1` and `addon_smoke.ps1` exit 1 with a message naming `-Godot` and `GODOT_PATH` |
| Wrong Godot version | Exit 1, print the version found and the one required |
| Templates missing | Exit 2, print the gate text, list the versions found |
| Export fails | Exit 3, print the last 40 output lines, keep the log in `build/` |
| Pack contains a forbidden path | Exit 5, print the matching fragment |
| Over the size budget | Exit 6, print the table and the three largest files |
| LICENSE has the placeholder | `package_addon.ps1` exits 7 unless `-AllowPlaceholder` is given |
| Smoke step fails | `addon_smoke.ps1` prints the failing step and its output tail, deletes the temp folder, exits 8 |
| Temp path check fails | The script refuses to delete anything and exits 9 |
| `ProjectSettings.save()` fails in `_enable_plugin` | Print a warning with the manual block location in the README; do not throw |
| Browser shows a shader or console error | The Agent records the exact text in `docs/progress.md` and stops for the User |
| A fallback is needed | The Agent proposes it with its look impact and waits for approval |

## Testing Strategy

### Why most of this feature is not property-tested

The export preset, the scripts, the zips, the browser behaviour and the documents are configuration,
infrastructure and prose. A property such as "for all inputs" has no meaning for a file that holds one
fixed set of values or for a run that depends on a GPU and a browser. These use example tests, a script
run and a manual checklist. Property tests cover only the three pure functions above.

### Property tests (gdUnit4 fuzzers, fixed seed 42, 500 iterations or more)

- Library: gdUnit4 6.2.3, already in the repository. No property testing is written from scratch.
- One test per property, each tagged with a comment
  `Feature: web-export-and-addon-release, Property N: <title>`.
- `test_ps1_globals.gd`: Property 1 (a fuzzer builds a random subset of the 12 names plus random extra
  names) and Property 2 (a loop over `DEFS`, so the "for all" is the 12 entries).
- `test_addon_boundary.gd`: Property 3 (a fuzzer builds random lines of letters, digits and spaces, picks a
  forbidden token and a line index, and checks the matcher). The matcher is a pure static function inside
  the test helper so the scan of the real folder and the property use the same code.

### Example tests

- `test_web_export_config.gd`: the preset keys of the Data Models table, the renderer, the two autoloads, no
  `display/window` keys.
- `test_web_safety_scan.gd`: no forbidden network or `user://` token in `game/lost_souls/` and the addon,
  plus a self-test string.
- `test_addon_boundary.gd`: the real addon folder is clean, including `demo/`.
- `test_addon_release_files.gd`: `plugin.cfg` version `1.0.0`, `LICENSE` and `CHANGELOG.md` exist, the
  README sections appear in the required order, every `PS1Settings` field named in the quirks table exists
  in `ps1_settings.gd`, and the README contains no `â€` or `Ã` mojibake.
- `test_credits_coverage.gd`: each `.ogg` and `.png` in the two folders is named in its `CREDITS.md`.

### Script and smoke runs (Agent)

- `export_web.ps1` with templates absent: expect exit 2 and the gate text. This works today.
- `export_web.ps1` after the Template_Gate: expect exit 0, the table, the zip.
- `package_addon.ps1`: expect the zip, the entry rules and the hash; expect exit 7 with the placeholder.
- `addon_smoke.ps1`: expect `SMOKE_OK`; with `-Windowed`, no shader error text.

### Manual checks (User)

The Browser_Checklist in `docs/web-build.md`, one row per item and browser, all `NOT VERIFIED` until
reported. Also: open `Project > Export` once and confirm Thread Support is off (task 3), enable the plugin in
a copy of a fresh project once if wanted, upload, set the repository public.

### Final run

`addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests` from `game/`, expecting the Baseline_Suite
(315 tests) plus the new tests, 0 failures, 0 orphans. Delete `game/reports/` and any log after reading.

## Steering and Requirements Compliance

| Rule | How this design follows it |
|---|---|
| `tech.md`: Godot 4 Compatibility, single-threaded web export | Preset has thread support off; renderer test in `test_web_export_config.gd` |
| `tech.md`: no `get_node` in `_process`, typed GDScript, functions under 40 lines | `PS1Globals` is static, typed and short; no per-frame code is added |
| `tech.md`: addon must not depend on game code | Boundary_Test, zip entry check, empty-project smoke |
| `tech.md`: all quirk settings in one `PS1Settings` resource | Unchanged; `PS1Globals` only defines the global names and defaults |
| `tech.md`: every shader formula has a pure function in `ps1_math.gd` | Unchanged; no shader formula is edited |
| `security.md`: no analytics or network calls, no `user://` loads | `test_web_safety_scan.gd` |
| `security.md`: do not install addons, MCP servers or templates | Template_Gate; scripts download nothing |
| `security.md`: pin versions, no "latest" | Version gate `4.7.2.stable`; gdUnit4 6.2.3 and godot-mcp 0.1.1 named in the README |
| `security.md`: MCP autoApprove stays empty | Not touched |
| `structure.md`: addon folder has no game code | Boundary_Test; the new `tools/` folder is flagged as Open Question 5 |
| `hackathon.md`: repo public, MIT visible, `.kiro/` committed, web build live | Requirement 20 |
| `AGENTS.md`: `feature/*` branch, small commits, docs updated, Claude noted | Requirements 19 and 21.6 |

### Requirements coverage

Every requirement 1 to 21 maps to a component and a verification in the Requirements-to-Verification Map
of `requirements.md`. Requirements that only the User can finish (2 gate, 6.2, 6.3, 6.5, 7.1 to 7.4, 9, 20
upload items) are covered by the Web_Doc, which tells the User what to run and records the result as
`NOT VERIFIED` until it is reported.
