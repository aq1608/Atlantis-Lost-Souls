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
