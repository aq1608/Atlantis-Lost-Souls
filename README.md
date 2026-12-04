# Atlantis: Lost Souls and PS1 Resurrect

> The PS1 is dead. We brought its GPU back to life.

Built for Kiroween 2026 (Resurrection category). The repository holds two things made together:

1. **PS1 Resurrect**, a free drop-in Godot 4 addon that recreates the PlayStation 1 GPU. Each hardware quirk can be switched on or off and tuned from the inspector through one `PS1Settings` resource.
2. **Atlantis: Lost Souls**, a first-person horror game that uses the addon, to show it works in a real game.

## Play

**[Play in the browser](https://aq1608.github.io/Atlantis-Lost-Souls/)** (GitHub Pages, single-threaded Web build)

The build is published from the `gh-pages` branch. It has been checked in Chrome; Firefox has not been tested yet.

## What it is

### PS1 Resurrect (addon)

The addon lives in `game/addons/ps1_resurrect/` and does not depend on any game code. It covers vertex jitter, affine texture warping, Gouraud lighting, blocky textures, 15-bit colour banding, dithering, low resolution and depth cueing. Every shader formula also exists as a pure GDScript function in `ps1_math.gd`, so it can be tested.

Install and usage: see [game/addons/ps1_resurrect/README.md](game/addons/ps1_resurrect/README.md).

To build the release zip (`build/ps1_resurrect-<version>.zip`), run `tools/package_addon.ps1` from the repository root. The script is part of the same release work and may not exist yet in every checkout.

### Atlantis: Lost Souls (game)

A cruise ship sank into deep water. You were one of the crew. When you wake up you have become a soul, and you have 7 days to find out what happened to the ship. Fear comes from fog, sound and what you cannot see.

## Scope

This submission is **Day 1 only**:

- Day 1 takes place inside the sunken ship. Target length is 5 to 10 minutes.
- One creature (the stalker) and one key clue about what happened to the ship.
- It ends on a "6 days remain" hook.

Out of scope: combat, inventory, save slots, multiplayer, multiple levels, Z-sorting emulation.

## Pillars

1. Faithful to real PS1 hardware. Every effect maps to a real hardware limit.
2. Atmosphere over action. Fear comes from fog and sound and what the player cannot see.
3. Small and finished beats big and broken.

## What comes next

Roadmap only. None of this is built yet.

- Days 2 to 7
- The outside map on the seabed around the ship
- More mythical deep-sea creatures

## Build and run

Requirements: Godot 4.7.2 stable with the Compatibility renderer, and PowerShell on Windows. The web export also needs the Godot 4.7.2 export templates installed in the editor.

- Open `game/project.godot` in Godot and press Play to run the game on the desktop.
- Web export: `tools/export_web.ps1` imports the project, exports the single-threaded `Web` preset to `build/web/`, checks the output and writes a zip. Pass `-Godot <path to the Godot executable>` or set `GODOT_PATH`.
- Publish: `tools/publish_web.ps1` copies the exported files to a local `gh-pages` branch. Use `-DryRun` first. It pushes only when you pass `-Push`. Enabling GitHub Pages is a step in the repository settings.
- Tests: from `game/`, run `addons/gdUnit4/runtest.cmd --ignoreHeadlessMode -a res://tests`.
- More detail and the browser checklist: `docs/web-build.md`.

The export is single-threaded, so it runs on a plain static host without special server headers.

## Credits and third-party disclosure

- **Textures:** CC0 textures from Screaming Brain Studios (Tiny Texture Pack 2), downscaled and recoloured. Per-file sources and processing are in `game/lost_souls/textures/CREDITS.md`.
- **Audio:** CC0 sounds from OpenGameArt and Freesound authors (gmason, Independent.nu, AntumDeluge, rubberduck, Thimras, RandomMind, bretbernhoft, Kinoton). All audio is CC0 except the thunder and rain files, which are CC-BY 3.0: "Thunder, Very Close, Rain, 01" by InspectorJ (www.jshaven.com), CC-BY 3.0, https://creativecommons.org/licenses/by/3.0/, edited (trimmed, looped, mono). Authors, source URLs and processing are in `game/lost_souls/audio/CREDITS.md`.
- **Font:** Caveat by Pablo Impallari, SIL Open Font License 1.1, used for the handwritten clue note. Source, pinned commit and checksum are in `game/lost_souls/fonts/CREDITS.md`.
- **gdUnit4** 6.2.3 by Mike Schulze, MIT licence. Used for unit and property-based tests, and kept in `game/addons/gdUnit4/`. It is not part of the addon release or the web build.
- **Godot MCP server** (`@coding-solo/godot-mcp`, pinned at 0.1.1). A development tool used while building. It is not part of the game.
- **Claude** had a supporting role: review, occasional fixes, the PS1 surface shader and `ps1_math.gd`, and the processing of some audio and texture files. Kiro was the main builder. The details are in `docs/kiro-usage.md`.

## History

This repository was created on 13 November 2026, during the hackathon. Everything in it was made during the hackathon. The first commit (2c168bb) brought in work begun earlier in the hackathon, before the repository was set up: the Kiro brief, docs.md, the PS1 surface shaders and ps1_math.gd (the shaders and ps1_math.gd were written by Claude, see docs/kiro-usage.md). Everything else was built in this repository afterwards.

## Licence

MIT. Copyright (c) 2026 aq1608. See [LICENSE](LICENSE).
