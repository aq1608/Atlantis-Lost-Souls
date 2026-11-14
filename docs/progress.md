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