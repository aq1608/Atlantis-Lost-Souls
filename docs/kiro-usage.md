# Kiro usage notes

- Claude (Claude Code) wrote the PS1 surface shader: `ps1_surface.gdshaderinc`, `ps1_surface.gdshader`, `ps1_surface_pixel_lit.gdshader`, the `[shader_globals]` in `project.godot`, and `ps1_math.gd`. Compiled and rendered on a test cube in Godot 4.7.2 (Compatibility renderer) with no shader errors.
- Kiro (ps1-renderer-core spec) added, on top of Claude's shaders: the `PS1Settings` resource (`ps1_settings.gd`, live quirk toggling via `apply()`), the test cube demo scene, and the gdUnit4 property-based test suite (snap + fog properties, 500 iterations, fixed seed). The surface shaders remain Claude's pre-existing contribution (disclosed above); these three are this spec's additions.
