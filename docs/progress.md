# Progress log

## Session 2026-11-14

### Project setup
- Created the steering files, AGENTS.md, hooks, and MCP config (Godot MCP enabled, Blender disabled).
- Installed gdUnit4 v6.2.3 into game/addons/gdUnit4 and gdtoolkit (gdformat/gdlint).
- Repo: main at the baseline commit; all work on feature/project-setup. MIT LICENSE and Godot .gitignore added.

### Spec 1: ps1-renderer-core (COMPLETE)
- Per-surface PS1 quirks on a test cube: vertex jitter, texture warping, nearest filtering, depth fog, Gouraud lighting.
- Added the addon plugin.cfg, PS1Settings resource, a test cube demo (keys 1/2/3 toggle snap/affine/fog live), and a gdUnit4 property suite.
- Closed the snap_ndc non-positive-resolution gap. Verified by eye in Godot 4.7.2 Compatibility.

### Spec 2: ps1-post-process (COMPLETE)
- Full-screen post pass: 320x240 SubViewport render, 15-bit (32-level) quantize, 4x4 Bayer dither before quantize, nearest upscale + letterbox.
- New: ps1_post.gdshader, PS1Viewport two-SubViewport node, PS1Math quantize/bayer_threshold/dither, PS1Settings post fields, a demo (keys 4/5/6 toggle post/quant/dither; the demo owns one PS1Settings and handles all six keys).
- Test suite at 36 tests, 0 failures. Quantize rounds with floor(x+0.5); parity tested against a float32 reference with a near-boundary carve-out.
- Known/authentic behaviors: flat colors between quant levels show a static dither dot pattern; non-integer window scales give uneven block sizes (exact blocks only at integer multiples).

### Next
- Spec 3: first-person-controller (per the brief schedule): player walks a gray box room through the PS1 renderer.
- Housekeeping: open a PR from feature/project-setup into main; fill in the LICENSE copyright holder before the repo goes public.

## Session 2026-11-17

### Spec 3: first-person-controller (COMPLETE)
- First game-side feature. Consumes the finished ps1_resurrect addon unchanged (no addon edits, no game symbols inside the addon).
- Player: first-person CharacterBody3D. Camera-relative WASD at 2.5 m/s, sprint 4.0, gravity + wall collision, mouse-look with pitch clamped to +/-85 degrees, a decoupled `footstep` signal emitted every 0.5 s (accumulator resets on stop).
- PlayerMath pure module (`direction`/`clamp_pitch`/`footstep_accumulate`) with a gdUnit4 property suite (fixed seed, 500+ iterations), mirroring the ps1_math pattern.
- Gray box room (10x3x10, subdivided surfaces for affine warp, collision, ps1_surface material, one light) rendered through PS1Viewport at 320x240.
- Input split to work around a SubViewport quirk: movement polled via the Input singleton; mouse-look forwarded from the top-level scene's `_input` (PS1Viewport's full-window Controls consume events before `_unhandled_input`). Click-to-capture, Esc releases.
- Eye-check passed: fixed camera eye-height to y=0.7 on Camera3D (1.6 m eye line) and swapped the room texture to a generated gray_box_albedo.png.
- Test suite at 45 tests, 0 failures. All 34 tasks complete. Committed in focused commits (player, level+input, tests, docs).

### Next
- Spec 4: flashlight (per the brief schedule, 18-20 Nov): toggle, flicker, and battery drain with tests passing. Likely a SpotLight3D on the player camera, toggled through an Input Map action, with pure testable math (battery never below 0, never increases while the light is on).
- Housekeeping (unchanged): open a PR from feature/project-setup into main; fill in the LICENSE copyright holder before the repo goes public.

## Session 2026-11-18

### Spec 4: flashlight (COMPLETE)
- Game-side feature on top of the finished PS1 addon and the unchanged first-person-controller Player (no addon edits, no game symbols in the addon, player.gd untouched).
- FlashlightMath pure module (clamped drain + deterministic tick-based flicker: quadratic dip chance, linear dip depth, bounded so dips never reach pure black for photosensitivity). Mirrors the PlayerMath/ps1_math pattern.
- Flashlight node: toggle via the flashlight_toggle Input Map action (key F), battery drains only while ON and auto-offs at empty (no recharge), tick-based flicker that worsens toward empty, a decoupled toggled(is_on) signal. SpotLight3D + Flashlight node mounted under the Player's PitchPivot so the beam follows the camera and renders through PS1Viewport.
- gdUnit4 property suite (seed 42, 500+ iters): battery never below 0, never increases while ON, flicker in [0,1], dips deeper and more frequent at low battery, purity/determinism. Plus a headless smoke test driving the real Input Map toggle path (toggle, auto-off, empty-battery gating).
- One bug caught during scene-load and fixed: FlashlightMath flicker locals (tick/raw/noise) inferred as Variant under warnings-as-errors; annotated explicit float.
- Eye-check passed (dark scratch room, 20 s battery): beam tracks yaw+pitch exactly through PS1, F toggles both ways with one signal each, flicker calm at full (~2 dips/s) ramping to ~6 dips/s near empty, auto-off at 19.97 s with toggled(false), F at empty is a no-op. Test suite at 55 tests, 0 failures. All 26 tasks complete. Committed in three focused commits (math+tests, node+scene+input+smoke, spec+docs).

### Next
- Spec 5 per the brief schedule (the stalker enemy / clue, or audio; check kiro-brief.md for the next dated item).
- Housekeeping (unchanged): open a PR from feature/project-setup into main; fill in the LICENSE copyright holder before the repo goes public.
