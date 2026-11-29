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
tools/                      PowerShell scripts: web export, publish to gh-pages, addon zip
docs/
  progress.md               session log for both agents
  kiro-usage.md             notes for the Devpost write-up

Naming: snake_case for files and folders. PascalCase for node names and class_name.
