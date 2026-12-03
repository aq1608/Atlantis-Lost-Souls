# Atlantis: Lost Souls — Kiro Project Brief

## How to use this file (instructions for Kiro)
Read this whole file before doing anything. Then follow these steps in order.
Stop and wait for my approval at each step marked APPROVAL.

1. Create every steering file in section 3 exactly as written in `.kiro/steering/`.
2. Create `AGENTS.md` at the repo root from section 4.
3. Create `docs/progress.md` as an empty file with a heading. `docs/kiro-usage.md` already exists. Keep its contents.
4. Create the empty folder structure from section 3 (structure.md).
5. Create the hooks from section 6.
6. Show me the MCP config from section 7. APPROVAL before writing `.kiro/settings/mcp.json`.
7. Create the spec for `ps1-renderer-core` only. Use EARS format for requirements.
   Keep tasks small enough to test one at a time. APPROVAL before starting tasks.
   Claude already wrote the surface shader, so some files exist. Build on them and don't replace them:
   `game/project.godot` (with `[shader_globals]`), `game/addons/ps1_resurrect/shaders/ps1_surface.gdshaderinc`,
   `ps1_surface.gdshader`, `ps1_surface_pixel_lit.gdshader`, `game/addons/ps1_resurrect/ps1_math.gd`
   and `docs/kiro-usage.md`. The first tasks are a test cube scene and gdUnit4 property tests for `PS1Math`.
8. Do not create other specs until I approve the current one is done.

About me: I am a beginner in games. I have some experience in coding but never made 2D or 3D games.
Explain what you do in plain language as you go. Prefer clever code where necessary.

---

## 1. Overview
Built for the Kiroween 2026 hackathon on Devpost in the **Resurrection** category.
Deadline: **4 December 2026 at 2:00 pm Pacific Time**. Feature freeze: **1 December 2026**.

Two deliverables built together:
1. **PS1 Resurrect**: a free drop-in Godot 4 addon that faithfully recreates the PlayStation 1 GPU.
2. **Atlantis: Lost Souls**: a short first-person horror game that showcases the addon.

Pitch: "The PS1 is dead. We brought its GPU back to life."

---

## 2. Schedule and specs
Create one spec at a time in `.kiro/specs/<name>/`.

| Dates | Spec | Done when |
|---|---|---|
| 11 to 13 Nov | `ps1-renderer-core` | Vertex jitter, texture warping, nearest filtering and depth fog work on a test cube |
| 13 to 15 Nov | `ps1-post-process` | 320x240 output with 15-bit colour and dithering |
| 15 to 17 Nov | `first-person-controller` | Player walks a gray box room through the PS1 renderer |
| 18 to 20 Nov | `flashlight` | Toggle, flicker and battery drain with tests passing |
| 20 to 23 Nov | `sunken-ship-day-1` | Day 1 inside the sunken ship: a 5 to 10 minute level built from simple shapes, with one key clue and a "6 days remain" ending |
| 23 to 25 Nov | `audio-atmosphere` | Ambience, dripping water and footsteps on each surface type |
| 25 to 28 Nov | `stalker-enemy` | Appears in fog and vanishes when lit. One chase moment. |
| 28 to 29 Nov | `quirk-toggle-menu` | In-game menu turns each quirk on and off live |
| 29 Nov to 1 Dec | `web-export-and-addon-release` | Web build live. Addon zipped with a README. |
| 2 to 4 Dec | Submission | Video, write-up, social post and blog post |

If behind schedule cut the chase moment first, then per-surface footsteps.
Never cut the quirk toggle menu or the web build.

### Example requirements for first-person-controller (EARS)
- WHEN the player presses W, A, S or D THE SYSTEM SHALL move the player relative to the camera at 2.5 m/s.
- WHILE the player holds Shift THE SYSTEM SHALL move the player at 4 m/s.
- WHEN the mouse moves THE SYSTEM SHALL rotate the camera with pitch limited to 85 degrees up or down.
- WHEN the game window loses focus THE SYSTEM SHALL release the mouse cursor.
- WHILE the player is moving on the ground THE SYSTEM SHALL play a footstep sound every 0.5 seconds.

---

## 3. Steering files (`.kiro/steering/`)

### product.md
```markdown
---
inclusion: always
---
# Product
Atlantis: Lost Souls. Two deliverables built together for Kiroween 2026 (Resurrection category).

## 1. PS1 Resurrect (Godot addon)
A free drop-in Godot 4 addon that faithfully recreates the PlayStation 1 GPU.
Audience: indie developers who want the PS1 look without days of shader work.
Each hardware quirk can be toggled on or off and tuned from the inspector.

## 2. Atlantis: Lost Souls (showcase game)
A first-person horror game set on a cruise ship that overturned and sank into deep water.
The player was one of the crew. When they "wake up" they find they have become a soul (a ghost),
and they have 7 days to find out what happened to the ship. Across the full game the player explores
the ship and the seabed outside it, finding clues and mythical creatures of the deep sea.
It proves the addon works in a real game.
Playable in the browser so judges can play in one click.

### Hackathon scope: Day 1 only
- Day 1 takes place inside the sunken ship only. Target length is 5 to 10 minutes.
- One creature (the stalker) and one key clue about what happened to the ship.
- It ends on a "6 days remain" hook.

### Roadmap (after the hackathon, not built now)
- Days 2 to 7
- The outside map on the seabed around the ship
- More mythical deep-sea creatures
Show these as "what comes next" in the video and write-up only.

## Pitch
"The PS1 is dead. We brought its GPU back to life."

## Pillars
1. Faithful to real PS1 hardware. Every effect maps to a real hardware limit.
2. Atmosphere over action. Fear comes from fog and sound and what the player cannot see.
3. Small and finished beats big and broken.

## Out of scope
Combat. Inventory. Save slots. Multiplayer. Multiple levels. Z-sorting emulation.
Days 2 to 7 and the outside map (roadmap only).
```

### tech.md
```markdown
---
inclusion: always
---
# Tech stack
- Godot 4 latest stable with the Compatibility renderer (required for web export)
- GDScript with static typing on every variable and function
- gdUnit4 for unit and property-based tests
- Blender for models (.glb). LibreSprite for textures. Audio as .ogg.

## Web export
- Single-threaded web export so it runs without special server headers
- Host on itch.io or GitHub Pages
- Target 60 fps on a mid-range laptop browser

## Addon rules
- The addon must not depend on any game code
- All quirk settings live in one PS1Settings resource
- Every shader formula also exists as a pure GDScript function in ps1_math.gd so it can be tested

## Code rules
- Use signals between nodes where practical
- Only two autoloads in the game: GameState and AudioManager
- Keep functions under 40 lines
- Input goes through the Input Map. Never hardcode keys.
- Start each script with class_name if other scripts use it
- Prefix private members with an underscore
- Use @onready for node references. Never call get_node in _process.
- Use delta for any movement or timer
```

### structure.md
```markdown
---
inclusion: always
---
# Project structure
game/
  project.godot
  addons/
    ps1_resurrect/          the reusable addon (no game code allowed here)
      plugin.cfg
      ps1_settings.gd       resource with all quirk toggles
      ps1_math.gd           pure functions mirrored from the shaders
      shaders/              ps1_surface.gdshader and ps1_post.gdshader
      nodes/                PS1Viewport scene and script
      README.md
    gdUnit4/
  lost_souls/               the showcase game
    player/
    level/
    enemy/
    ui/                     includes the quirk toggle menu
    audio/
    textures/
    models/
  tests/                    gdUnit4 tests
docs/
  progress.md               session log for both agents
  kiro-usage.md             notes for the Devpost write-up

Naming: snake_case for files and folders. PascalCase for node names and class_name.
```

### ps1-fidelity.md
```markdown
---
inclusion: fileMatch
fileMatchPattern: ["game/addons/ps1_resurrect/**", "game/tests/**"]
---
# PS1 hardware quirks to recreate
Each quirk must have its own toggle in PS1Settings and a comment naming the hardware cause.

| Quirk | Hardware cause | How to recreate |
|---|---|---|
| Vertex jitter | GTE used fixed-point math with no subpixel precision | Snap clip-space positions to a pixel grid in the vertex shader |
| Texture warping | No perspective correction (affine mapping) | Multiply UV by w in vertex and divide in fragment |
| Gouraud lighting | Lighting was calculated per vertex | Use vertex lighting render mode where supported |
| Blocky textures | No texture filtering or mipmaps | Nearest filtering and mipmaps off. Max texture size 256x256. |
| Color banding | 15-bit color (5 bits per channel) | Quantize to 32 levels per channel in post |
| Dithering | Hardware hid banding with ordered dither | 4x4 Bayer matrix applied before quantizing |
| Low resolution | Common output was 320x240 | Render to a SubViewport and upscale with nearest filtering |
| Depth cueing | GTE faded colors toward a far color by depth | Linear fog from a near to far distance |

Not recreated: missing z-buffer and polygon sorting. Document this as a known limit.

## Rules
- Shader math and ps1_math.gd must give the same results. Update both together.
- Every setting must update live while the game runs.
```

### testing.md
```markdown
---
inclusion: fileMatch
fileMatchPattern: "game/**/*.gd"
---
# Testing
Use gdUnit4. Use its fuzzers for property-based tests. Run 500 or more iterations with a fixed seed.

## Required properties
- Vertex snap: output always lands on the grid. Snapping twice equals snapping once.
- Color quantize: output has at most 32 levels per channel. Error is never more than one step.
- Dither matrix: all thresholds are between 0 and 1 and unique.
- Flashlight battery: never below 0. Never increases while the light is on.
- Enemy lit timer: the enemy always relocates within 1 second of continuous light.

Any pure logic function gets a test before it is used in a scene.
```

### security.md
```markdown
---
inclusion: always
---
# Security
- Never put API keys or tokens in the repo or steering files
- Do not install addons or MCP servers without asking me first
- Pin dependency versions. Do not use "latest".
- Do not load or execute files from user:// paths without validating them
- Do not add analytics or network calls to the game
- Keep MCP autoApprove lists empty
```

### hackathon.md
```markdown
---
inclusion: manual
---
# Kiroween 2026 submission checklist
Deadline: 4 December 2026 at 2:00 pm Pacific Time.
- [ ] Repo is public with the MIT license visible on GitHub
- [ ] .kiro/ is committed and not in .gitignore
- [ ] Web build is live and linked
- [ ] Video is under 3 minutes and shows the effects toggle in the first 30 seconds
- [ ] Write-up covers specs, steering, hooks, MCP, property-based testing and powers using docs/kiro-usage.md
- [ ] Disclose third-party code (gdUnit4 and Godot MCP) and Claude's supporting role
- [ ] Note that the root README states that the repository was created during the hackathon and that the first commit brought in work begun earlier in the hackathon
- [ ] Social post starts with #KiroweenHackathon26 and is written by me
- [ ] Blog post mentions Kiroween 2026
```

---

## 4. AGENTS.md (repo root)
```markdown
# Working agreement
Kiro is the main builder. Claude assists with review and occasional fixes.
Kiro works on feature/* branches. Claude works on ccr-* branches.
- Pull before starting work and commit small focused changes
- Never force push or rewrite another agent's branch
- Merge through pull requests only
- Update docs/progress.md at the end of each session
- When Claude contributes code note it in docs/kiro-usage.md for disclosure
```

---

## 5. Tools I install myself
- Godot 4 (latest stable). Installed: 4.7.2, standard edition
- Node.js 18 or newer. Installed: 22.12.0
- Python 3 with `pip install gdtoolkit` for gdlint and gdformat
- gdUnit4 from the Godot Asset Library
- Blender (only when modelling starts)

---

## 6. Hooks (`.kiro/hooks/`)

### lint-gdscript.kiro.hook
```json
{
  "enabled": true,
  "name": "Lint GDScript",
  "description": "Run gdlint and gdformat on edited GDScript files",
  "version": "1",
  "when": { "type": "fileEdited", "patterns": ["game/**/*.gd"] },
  "then": { "type": "askAgent", "prompt": "Run gdformat and gdlint on the edited file. Fix any lint errors." }
}
```

### smoke-test.kiro.hook
```json
{
  "enabled": true,
  "name": "Smoke test",
  "description": "Run tests and launch the game headless to catch errors",
  "version": "1",
  "when": { "type": "userTriggered" },
  "then": { "type": "askAgent", "prompt": "Run the gdUnit4 tests headless, then run godot --headless --path game --quit-after 300. Report any failures." }
}
```

### progress-log.kiro.hook
```json
{
  "enabled": true,
  "name": "Update progress log",
  "description": "Keep docs/progress.md current for the other agent",
  "version": "1",
  "when": { "type": "userTriggered" },
  "then": { "type": "askAgent", "prompt": "Summarize what changed this session and what is next. Append it to docs/progress.md." }
}
```

### kiro-usage-log.kiro.hook
```json
{
  "enabled": true,
  "name": "Log Kiro usage",
  "description": "Collect notes for the Devpost write-up",
  "version": "1",
  "when": { "type": "agentStop" },
  "then": { "type": "askAgent", "prompt": "If this session used a spec, hook, steering file, MCP tool or property test in a notable way, add one short bullet to docs/kiro-usage.md describing it. Skip if nothing notable happened." }
}
```

---

## 7. MCP servers (`.kiro/settings/mcp.json`)
APPROVAL required before creating this file.

| Server | Purpose | Enabled |
|---|---|---|
| Godot MCP (github.com/Coding-Solo/godot-mcp, npm `@coding-solo/godot-mcp@0.1.1`) | Launch the game, read errors, edit scenes | Yes |
| Blender MCP (github.com/ahujasid/blender-mcp) | Create simple models | No, until modelling starts |

Godot 4.7.2 (standard edition, not .NET) is installed at
`C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe`.

```json
{
  "mcpServers": {
    "godot": {
      "command": "npx",
      "args": ["-y", "@coding-solo/godot-mcp@0.1.1"],
      "env": { "GODOT_PATH": "C:/Users/lophiiformes/AppData/Local/Programs/Godot/Godot_v4.7.2-stable_win64.exe" },
      "disabled": false,
      "autoApprove": []
    },
    "blender": {
      "command": "uvx",
      "args": ["blender-mcp"],
      "disabled": true,
      "autoApprove": []
    }
  }
}
```

Security: Blender MCP can run any Python inside Blender. Keep it disabled unless modelling.

---

## 8. Powers
- Check the Powers panel for a Godot power. Do not install one without asking me.
- After `ps1-renderer-core` is done create a local power called `ps1-resurrect`.
  It bundles the ps1-fidelity steering and usage notes so any Kiro agent can use the addon.
  Guide: https://kiro.dev/docs/powers/create/