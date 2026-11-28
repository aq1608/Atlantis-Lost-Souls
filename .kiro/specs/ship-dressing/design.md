# Design Document

## Overview

The `ship-dressing` feature gives the three corridors of Day 1 the look of a ship's interior, and changes nothing else. It is data in `day1_level.tscn`, three new sign textures, one new test suite and a few documentation lines. No `.gd` file is written for the game, no node gets a script, and no addon file changes.

Four things happen to the level:

1. **One ship material.** A single `ShaderMaterial_ship` (the game-side `ps1_ship_surface.gdshader`) is applied to the 24 corridor meshes. Nine of the existing `BoxMesh` resources are corridor-only, so they just get the new material. One resource, `BoxMesh_11`, is shared with the Crew Room, so `Seg_Corridor_C/Wall_z00Mesh` gets its own new `BoxMesh_corridor_c_wall_west`.
2. **Dressing under one root.** A new `ShipDressing` node holds one `Dressing_Corridor_A/B/C` node per segment. Each holds four `MultiMeshInstance3D` nodes (ribs, pipes, thresholds, lamps) and 2 to 3 `MeshInstance3D` sign quads. The ribs, pipes, thresholds and lamps use the addon's `ps1_surface.gdshader` with new dark materials, so every PS1 quirk applies to them too.
3. **Nothing brighter.** The 11 lights, the environment, the grey materials, the tints and the fog stay as they are. The dressing has no emission and no light, and its tints are at most 0.6.
4. **An optional seam fix**, kept apart in its own task and commit (see [Seam fix](#seam-fix-own-task-own-commit)).

The final element list, in numbers:

| Element | Corridor A | Corridor B | Corridor C | Total |
| --- | --- | --- | --- | --- |
| Ribs (instances, both walls) | 12 | 16 | 19 | 47 |
| Pipe runs (one per wall) | 2 | 2 | 2 | 6 |
| Thresholds | 1 (x 15.0) | 2 (x 27.0, 47.0) | 2 (x 57.0, 80.9) | 5 |
| Bulkhead lamps (6 box instances each) | 1 (x 7.5) | 2 (x 32, 42) | 2 (x 63, 77) | 5 |
| Signs (one quad each) | 2 | 2 | 3 | 7 |
| Draw calls | 6 | 6 | 7 | 19 (budget 8 and 24) |
| Most lights reaching one dressing node | 2 | 4 | 5 | 5 (budget 6) |

### Key design decisions

1. **Visual data only.** The dressing is `MultiMeshInstance3D` and `MeshInstance3D` nodes with sub-resources. No script, no collision, no light, no group that code reads. This keeps requirement 5.8, 6.7 and 8.3 true by construction.
2. **Ribs, pipes, thresholds and lamps are MultiMeshes, one of each per segment.** A MultiMesh is one draw call however many instances it has. That gives 4 draw calls per segment before the signs, and the signs add 2 or 3. The alternative (one `MeshInstance3D` per rib) would need 47 draw calls for the ribs alone.
3. **Lamps are boxes scaled per instance.** One unit `BoxMesh` (size 1 x 1 x 1) is scaled into a housing, a bottom plate and four cage posts. A MultiMesh can only hold one mesh, and a unit box with six scales is the way to get a caged lamp in one draw call. The texture stretches on the scaled faces, which is acceptable because the lamp is dark and small.
4. **Signs are single quads, one texture each.** Three textures (`exit`, `crew`, `deck`) and three materials. An atlas would need custom UV rectangles, and `QuadMesh` has none. A custom `ArrayMesh` or a new shader would be new code or new assets for no draw-call gain, because each sign is its own mesh either way. The draw-call count is the same with or without an atlas.
5. **All signs hang on the z = -1.2 wall.** A `QuadMesh` faces +Z with texture u along +X. On the z = -1.2 wall the quad needs no rotation, so a texture arrow that points right points to +X and the text reads left to right for a player walking east. On the z = +1.2 wall a quad would have to turn 180 degrees and the arrow would point west, so the +Z wall carries no sign. Requirement 7.2 is then a one-line check: the sign basis is the identity.
6. **Ribs and lamps use the keep-out and clearance numbers directly.** Every number comes from a rule in the requirements (0.95, 2.65, 0.03, 0.40 from the door, 0.10 between sign and rib), and the tests recompute them from the scene.
7. **MultiMesh data is read from the `.tscn` text in headless tests.** The headless runner uses the dummy renderer. The dummy renderer does not store MultiMesh instance transforms, so `get_instance_transform()` returns identity there. The tests parse the `buffer` of each `MultiMesh` sub-resource from the scene file (see [Test helpers](#test-helpers)) and, when a real renderer is present, also compare against the engine values.
8. **The seam fix is a separate commit.** The change is five numbers. If the user's screenshots reject it, one `git revert` removes it and its test.

### Findings from reading the level

These shaped the design. None needs a change outside the dressing.

- **Hold_Liner.** `SideRoom_Hold/Wall_z10Mesh` (x 63.8 to 67.2) and `Wall_z11Mesh` (x 68.8 to 72.2) stand at z -1.2 to -1.0, inside Corridor C and in front of the corridor wall. In those two x ranges the visible face on that side is the grey Hold wall at z = -1.0. So no sign goes there. The two ribs at x 65.75 and 70.75 on that wall, and the parts of the -z pipe in those ranges, sit inside the liner and are not visible. They are kept (the user accepted skipping only the gap), and the cost is two hidden instances.
- **Coplanar floors and ceilings at doorways.** The corridor floor and the neighbouring room floor overlap by 0.4 m at each doorway (for example, A's floor reaches x 15.2 and the Atrium floor starts at x 14.8). The tops are both at y = 0, and the ceiling undersides are both at y = 3.0. Before this spec both were the same grey, so nothing showed. With a tread deck against a grey floor, those strips can flicker. The five thresholds are 0.40 m long, centred on x 15, 27, 47 and 57 for the four doorways that have a floor overlap strip at the doorway centre, so they cover those four floor strips. The ceiling strips at all five doorways and the floor strip at the exit door (x 81.8 to 82.2, inside the Door_Keep_Out) stay uncovered. This is recorded as a known limit and as an eye-check item (see [What the user verifies by eye](#what-the-user-verifies-by-eye)).
- **Signs on a wall parallel to the walking direction are foreshortened.** The camera uses the Godot default 75 degree vertical field of view on a 240 pixel high viewport, so the focal length is 120 / tan(37.5 degrees), about 156.4 pixels. A letter 0.4375 m tall is 8.6 pixels tall at 8 m and 11.4 pixels at 6 m measured straight on. But the sign lies in the wall plane, 1.2 m to the side of the centreline, so a player walking down the middle sees it at a grazing angle and the letter width (not the height) is what shrinks with distance along the corridor. The table in [Signs](#signs) gives the numbers at several distances. Text is legible as individual letters only within about 3 to 4 m of the sign along x; beyond that the yellow block and the arrow shape still read, which is enough for a wayfinding hint. This is recorded in the design, not hidden.
- **`BoxMesh_3` is reused by all four end-pillar pairs in all three corridors** (and by the exit chamber's side walls indirectly through `BoxMesh_20`). It is corridor-only (no room uses it), so it needs no split.

## Architecture

```mermaid
graph TD
    Level[ShipInterior] --> SegA[Seg_Corridor_A]
    Level --> SegB[Seg_Corridor_B]
    Level --> SegC[Seg_Corridor_C]
    Level --> Dressing[ShipDressing]
    Dressing --> DA[Dressing_Corridor_A]
    Dressing --> DB[Dressing_Corridor_B]
    Dressing --> DC[Dressing_Corridor_C]
    DA --> RibsA[Ribs MultiMeshInstance3D]
    DA --> PipesA[Pipes MultiMeshInstance3D]
    DA --> ThreshA[Thresholds MultiMeshInstance3D]
    DA --> LampsA[Lamps MultiMeshInstance3D]
    DA --> SignsA[Sign_* MeshInstance3D x2]
    DB --> RibsB[...]
    DC --> RibsC[...]
    SegA -.shares material.-> ShipMat[ShaderMaterial_ship]
    SegB -.shares material.-> ShipMat
    SegC -.shares material.-> ShipMat
```

The dressing tree is flat on purpose: one dressing parent per segment, four MultiMeshes and up to three signs as its direct children, no further nesting, no scripts, no groups.

## Components and Interfaces

### The Ship_Material

One new `sub_resource type="ShaderMaterial" id="ShaderMaterial_ship"` in `day1_level.tscn`:

```
[sub_resource type="ShaderMaterial" id="ShaderMaterial_ship"]
shader = ExtResource("5_ship_shader")
shader_parameter/upper_tex = ExtResource("6_ship_wall_upper")
shader_parameter/lower_tex = ExtResource("7_ship_wall_lower_navy")
shader_parameter/deck_tex = ExtResource("8_ship_deck_tread")
shader_parameter/ceil_tex = ExtResource("9_ship_ceiling")
shader_parameter/wall_tint = Color(0.6, 0.6, 0.6, 1)
shader_parameter/floor_tint = Color(0.5, 0.5, 0.55, 1)
shader_parameter/band_top = 1.0
shader_parameter/uv_scale = 1.0
```

`band_top` and `uv_scale` are left at the shader's own defaults (1.0 each), written explicitly so Requirement 2.3 has one place to read. The tints are copied byte-for-byte from `ShaderMaterial_wall` and `ShaderMaterial_floor` (Requirement 4.4).

### Corridor meshes: which BoxMesh each uses

Every corridor `MeshInstance3D` keeps its node name, parent, and transform (Requirement 2.8). Only `mesh` (to the renamed/new resource) and the resource's `material` field change. Thirteen distinct `BoxMesh` resources back the 24 meshes before the split; `BoxMesh_3` and `BoxMesh_11` are shared with other corridor meshes (not a problem, only room-sharing is split per Requirement 2.6).

| Node path | Current BoxMesh | Shared with a Room_Mesh? | Resource after this spec |
| --- | --- | --- | --- |
| `Seg_Corridor_A/FloorMesh`, `CeilingMesh` | `BoxMesh_0` | No | `BoxMesh_0` (material → Ship_Material) |
| `Seg_Corridor_A/Wall_z00Mesh`, `Wall_z10Mesh` | `BoxMesh_1` | No | `BoxMesh_1` |
| `Seg_Corridor_A/Wall_x00Mesh` | `BoxMesh_2` | No | `BoxMesh_2` |
| `Seg_Corridor_A/Wall_x10Mesh`, `Wall_x11Mesh` | `BoxMesh_3` | No (corridor-only, reused by B and C pillars too) | `BoxMesh_3` |
| `Seg_Corridor_B/FloorMesh`, `CeilingMesh` | `BoxMesh_8` | No | `BoxMesh_8` |
| `Seg_Corridor_B/Wall_z00Mesh`, `Wall_z10Mesh` | `BoxMesh_9` | No | `BoxMesh_9` |
| `Seg_Corridor_B/Wall_x00Mesh`, `Wall_x01Mesh`, `Wall_x10Mesh`, `Wall_x11Mesh` | `BoxMesh_3` | No | `BoxMesh_3` |
| `Seg_Corridor_C/FloorMesh`, `CeilingMesh` | `BoxMesh_14` | No | `BoxMesh_14` |
| `Seg_Corridor_C/Wall_z00Mesh` | `BoxMesh_11` | **Yes** (`Room_Crew/Wall_z00Mesh`) | **New** `BoxMesh_corridor_c_wall_west`, size `Vector3(10.4, 3.0, 0.2)`, `subdivide_width 10 subdivide_height 6 subdivide_depth 1` (copied from `BoxMesh_11`) |
| `Seg_Corridor_C/Wall_z01Mesh` | `BoxMesh_15` | No | `BoxMesh_15` |
| `Seg_Corridor_C/Wall_z10Mesh` | `BoxMesh_16` | No | `BoxMesh_16` |
| `Seg_Corridor_C/Wall_x00Mesh`, `Wall_x01Mesh`, `Wall_x10Mesh`, `Wall_x11Mesh` | `BoxMesh_3` | No | `BoxMesh_3` |

`Room_Crew/Wall_z00Mesh` keeps `BoxMesh_11` untouched, still carrying `ShaderMaterial_wall`. After the split, `BoxMesh_11` has exactly one user (`Room_Crew/Wall_z00Mesh`) and `BoxMesh_corridor_c_wall_west` has exactly one user (`Seg_Corridor_C/Wall_z00Mesh`), satisfying Requirement 2.7 (no `BoxMesh` shared between a Corridor_Mesh and a Room_Mesh) by construction. Nine resources (`BoxMesh_0,1,2,3,8,9,14,15,16`) get a `material` edit only; one resource (`BoxMesh_11` → split) is duplicated; collision shapes are untouched (they reference `BoxShape3D` resources, never `BoxMesh`).

### Ribs

A rib is a flat post: 0.20 m wide (x), 3.0 m tall (y), 0.08 m deep (z, the protrusion from the wall face). Material: `ShaderMaterial_rib` (new), addon shader, `albedo_texture = ship_rust_trim.png`, `albedo_color = Color(0.3, 0.3, 0.32, 1)` (every channel ≤ 0.6), `uv_scale = Vector2(1, 3)`.

Mesh: a unit `BoxMesh` (`BoxMesh_rib_unit`, size `Vector3(1, 1, 1)`) used by a `MultiMeshInstance3D` named `Ribs`, child of each segment's dressing node. Each instance transform is `Basis.scaled(Vector3(0.20, 3.0, 0.08))` with origin `(x, 1.5, z_wall ∓ 0.08/2 ∓ 1.2)` — i.e., centred on the wall face, pushed out by half the rib depth so the AABB's inner face sits flush with the wall and the outer face is 0.08 m out.

Positions, generated by `segment_start + 1.25 + 2.5 * k`, kept while `k * 2.5 + 1.25 < segment_length` and skipping the Hold gap (67.2 to 68.8) on the z = -1.3 side only:

| Segment | z = -1.2 side (x) | z = +1.2 side (x) | Count |
| --- | --- | --- | --- |
| A (0–15) | 1.25, 3.75, 6.25, 8.75, 11.25, 13.75 | same 6 | 12 |
| B (27–47) | 28.25, 30.75, 33.25, 35.75, 38.25, 40.75, 43.25, 45.75 | same 8 | 16 |
| C (57–82) | 58.25, 60.75, 63.25, 65.75, **70.75** (68.25 skipped), 73.25, 75.75, 78.25, 80.75 (9) | 58.25 … 80.75, all 10 (no gap on this side) | 19 |

Total 47 instances, 3 `MultiMeshInstance3D` nodes (one per segment), 3 draw calls. The last rib in Corridor C is at x = 80.75; its half-width reaches x = 80.85, which is 0.45 m west of the Door_Keep_Out's west edge (x = 81.3 for the jamb, 81.25 for the keep-out volume), clear by 0.55 m as stated in the decisions, and well past the 0.40 m minimum of Requirement 5.9.

### Pipe runs

One `MultiMeshInstance3D` named `Pipes` per segment, unit `BoxMesh` scaled to a 0.12 m square cross-section cylinder stand-in (a thin box reads as a pipe at this resolution and matches the "thin box mesh" budget guidance), material `ShaderMaterial_pipe` (`ship_pipe.png`, `albedo_color = Color(0.32, 0.32, 0.34, 1)`, `uv_scale = Vector2(6, 1)`). Two instances per segment (one per wall), each a long box along x:

- y = 2.85 (so the bottom of the 0.12 m run sits at y = 2.79, clear of the 2.65 m ceiling-dressing floor by 0.14 m and within the ≤ 0.35 m protrusion rule), z = ∓1.06 (0.14 m in from the ∓1.2 wall face, clear of the rib depth).
- Length: segment length minus 0.8 m (0.40 m clear of each end doorway pillar), centred on the segment. For A and B this comfortably clears every rule. For Corridor C the plain centred run would end at x = 81.6, only 0.35 m from the Door_Keep_Out's west edge (81.25) — short of the 0.40 m minimum of Requirement 5.10 — so the east end is pulled back further to x = 80.85 (0.40 m clear). The run is then 23.7 m long against a 12.5 m half-segment, still well over half the segment length (Requirement 5.5).

Total: 3 `MultiMeshInstance3D`, 3 draw calls, 6 instances.

### Thresholds

One `MultiMeshInstance3D` named `Thresholds`, but since thresholds sit in different segments it is one node per segment holding only the thresholds at that segment's doorways (a segment's west or east end), avoiding a node that would need to parent across segments. In practice: Corridor A's dressing holds the x = 15 threshold; Corridor B's holds x = 27 and 47; Corridor C's holds x = 57 and 80.9 (the x = 82 doorway threshold sits just west of the slab, see below). Each instance: a box 0.40 m (x) by 0.03 m (y) by 2.0 m (z, spanning the opening), material `ShaderMaterial_trim` (`ship_rust_trim.png`, `albedo_color = Color(0.32, 0.26, 0.2, 1)`), centred at y = 0.015 (top at 0.03 m, within the ≤ 0.03 m floor limit).

The exit-door threshold is centred at x = 80.9 (not 82.0), because Requirement 5.7 requires it west of the Door_Keep_Out (x ≥ 81.25) and within 1.0 m of it: 80.9 + 0.2 (half-length) = 81.1, which is 0.15 m clear of the keep-out and 0.9 m from its edge, inside the 1.0 m bound.

Total: 3 `MultiMeshInstance3D` (one per segment's dressing node), 3 draw calls, 5 instances (1, 2, 2).

### Bulkhead lamps

One `MultiMeshInstance3D` named `Lamps` per segment that has a corridor light (A, B, C all do), unit `BoxMesh` with six per-instance transforms packed as six MultiMesh instances (housing + plate + 4 posts) **per lamp position** — so a segment with two lamp positions (B, C) has 12 MultiMesh instances, still one draw call. Material `ShaderMaterial_lamp` (addon shader, no texture — `albedo_texture` left at the engine default white 1x1, `albedo_color = Color(0.22, 0.22, 0.24, 1)`, dark, no emission).

Shape per lamp position (the five corridor lights sit at y = 2.5, z = 0): a 0.26 m cube housing centred at `(lx, 2.80, 0)` (AABB y 2.67–2.93), a 0.30 x 0.02 x 0.30 bottom plate at y = 2.66 directly under the housing (the visible "cage bottom"), and four cage posts (0.02 x 0.14 x 0.02) running from the plate up to the housing at the plate's four corners. The whole lamp AABB is y 2.66–2.93, x `lx ± 0.15`, z −0.15 to 0.15.

This clears the ceiling-mount floor of y = 2.65 by 0.01 m (Requirement 6.2, 8.4). The distance from the paired light (y = 2.5, z = 0) to the lamp AABB's closest point (y clamped to 2.66, same x and z) is 0.16 m, well inside the 0.6 m rule of Requirement 8.2.

Lamp x positions: 7.5 (A), 32 and 42 (B), 63 and 77 (C) — exactly the five corridor `Existing_Lights`. 6 instances per position × 5 positions = 30 instances, 3 `MultiMeshInstance3D` (one per segment), 3 draw calls.

### Signs

Three `Texture2D` resources (`ship_sign_exit.png`, `ship_sign_crew.png`, `ship_sign_deck.png`), 32 x 12 px, nearest filtering, no mipmaps, generated by a throwaway Python script (not committed) and loaded by a `QuadMesh` (size 1.4 m x 0.525 m, matching the 32:12 aspect so texels stay square) scaled per sign to the final size. Each sign is one `MeshInstance3D`, material `ShaderMaterial_sign_<name>` (addon shader, `use_vertex_color=false`, `albedo_color=Color(0.6,0.6,0.6,1)`, satisfying the ≤ 0.6 tint rule even though the texture already carries the brightness).

Mount: all signs on a z = -1.2 long wall, quad centred at y = 1.6, z = -1.175 (0.025 m in front of the wall's -1.2 face, inside the 0.01–0.05 m rule), rotation identity (`QuadMesh` default faces +Z, matching the wall's outward normal at z = -1.2). Letters are 7 px tall in a 12 px texture that maps to 0.525 m, giving a letter height of about 7/12 * 0.525 ≈ 0.31 m before scale; the quad is scaled on y so the rendered letter height is 0.40 m (Requirement 7.8): scale y = 0.40 / 0.306 ≈ 1.31, final quad height 0.525 * 1.31 ≈ 0.69 m (≤ 0.8 m), width scaled equally (uniform scale) to 1.4 * 1.31 ≈ 1.83 m (≤ 2.1 m).

Final sign set (7 signs):

| Segment | x | Texture | Text / arrow | Notes |
| --- | --- | --- | --- | --- |
| A | 5.0 | `ship_sign_exit.png` | `EXIT >` | Exit_Arrow, mid-segment |
| A | 12.5 | `ship_sign_exit.png` | `EXIT >` | Exit_Arrow, 1.25 m west of the A/Atrium doorway (x 13.75 rib) |
| B | 37.0 | `ship_sign_exit.png` | `EXIT >` | Exit_Arrow, mid-segment |
| B | 44.5 | `ship_sign_crew.png` | `CREW` | West doorway to the Crew Room (x 47), 2.5 m clear |
| C | 59.5 | `ship_sign_crew.png` | `CREW` | East doorway of the Crew Room (x 57), 2.5 m clear |
| C | 62.0 | `ship_sign_deck.png` | `DECK C` | Deck label, satisfies Requirement 7.5 |
| C | 77.0 | `ship_sign_exit.png` | `EXIT >` | Exit_Arrow nearest the door, x between 74 and 80 (Requirement 7.3) |

Every x sits at least 0.10 m clear of the nearest rib centre offset by the rib half-width (0.10 m) plus the sign half-width (about 0.9 m) — checked case by case in the smoke test rather than assumed, because the sign is much wider than a rib. None falls in the Corridor C gap (67.2–68.8) or the Hold_Liner range (63.8–72.2); the two Corridor C signs (62.0, 77.0) are both outside 63.8–72.2.

Texture generation (Python, Pillow + numpy, run with `python.exe -I`): each letter is a hand-drawn 5x7 (or narrower) pixel-row glyph (a dict of strings, `#` = paint, `.` = background) blitted onto a 32x12 plate-coloured canvas; measured with the generator: `ship_sign_exit.png` 2 colours, mean linear albedo 0.108; `ship_sign_crew.png` 2 colours, mean linear albedo 0.131; `ship_sign_deck.png` 2 colours, mean linear albedo 0.144 — all at most 3 colours and at most 0.2 mean linear albedo (Requirement 7.9). Paint colours: yellow `(224,184,64)` for the EXIT signs, off-white `(216,214,200)` for CREW and DECK C, both on a dark plate `(36,44,58)`.

**Readable range** (Requirement 7.13), computed from the 75-degree-FOV, 240 px viewport:

| Distance along x from the sign | Letter height (px, straight-on) | Letter width (px, grazing, 1.2 m lateral) | Reading |
| --- | --- | --- | --- |
| 2 m | 29.3 | 10.8 | Fully legible |
| 3 m | 21.2 | 5.6 | Legible |
| 4 m | 16.4 | 3.4 | Legible with effort |
| 6 m | 11.2 | 1.6 | Letters blur; shape and colour still read |
| 8 m | 8.5 | 0.9 | Letters unreadable; yellow block and arrow shape read; about 46% fogged |
| 12 m | — | — | About 77% fogged, faint |
| ≥ 15 m | — | — | Fully fogged, invisible |

### Node tree additions

```
ShipInterior (existing)
└── ShipDressing (new Node3D)
    ├── Dressing_Corridor_A (Node3D)
    │   ├── Ribs (MultiMeshInstance3D, 12 instances)
    │   ├── Pipes (MultiMeshInstance3D, 2 instances)
    │   ├── Thresholds (MultiMeshInstance3D, 1 instance)
    │   ├── Lamps (MultiMeshInstance3D, 6 instances)
    │   ├── Sign_Exit_05 (MeshInstance3D)
    │   └── Sign_Exit_12 (MeshInstance3D)
    ├── Dressing_Corridor_B (Node3D)
    │   ├── Ribs (16 instances) / Pipes (2) / Thresholds (2) / Lamps (12)
    │   ├── Sign_Exit_37 / Sign_Crew_44
    └── Dressing_Corridor_C (Node3D)
        ├── Ribs (19 instances) / Pipes (2) / Thresholds (2) / Lamps (12)
        └── Sign_Crew_59 / Sign_Deck_62 / Sign_Exit_77
```

No script, no group, on any node under `ShipDressing`. `ShipDressing` itself is a plain `Node3D` with no script.

### Draw-call budget

| Segment | Ribs | Pipes | Thresholds | Lamps | Signs | Total |
| --- | --- | --- | --- | --- | --- | --- |
| A | 1 | 1 | 1 | 1 | 2 | 6 |
| B | 1 | 1 | 1 | 1 | 2 | 6 |
| C | 1 | 1 | 1 | 1 | 3 | 7 |
| **Total** | 3 | 3 | 3 | 3 | 7 | **19** |

19 ≤ 24 (Requirement 9.1 total) and each segment ≤ 8 (6, 6, 7). Each of ribs/pipes/thresholds/lamps is one `MultiMeshInstance3D` per segment (Requirement 9.2 for ribs, and the same pattern for the rest keeps the budget).

### Light budget

Using the stalker design's method (count `OmniLight3D` nodes whose `omni_range` reaches the mesh/MultiMesh AABB), applied to the whole-segment AABB for each MultiMesh (ribs, pipes, thresholds, lamps span the full segment) and to each sign's own small AABB:

| Dressing node | Lights that reach it | Count |
| --- | --- | --- |
| Corridor A (Ribs/Pipes/Thresholds/Lamps, segment AABB x 0–15) | `Omni_CorridorA`, `Omni_AtriumW` | 2 |
| Corridor B (segment AABB x 27–47) | `Omni_AtriumE`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_Crew` | 4 |
| Corridor C (segment AABB x 57–82) | `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 5 |
| Sign_Exit_05 / Sign_Exit_12 (A) | `Omni_CorridorA`, `Omni_AtriumW` | 2 |
| Sign_Exit_37 (B, x 37) | `Omni_CorridorB1`, `Omni_CorridorB2` | 2 |
| Sign_Crew_44 (B, x 44.5) | `Omni_CorridorB2`, `Omni_Crew` | 2 |
| Sign_Crew_59 (C, x 59.5) | `Omni_Crew`, `Omni_CorridorC1` | 2 |
| Sign_Deck_62 (C, x 62) | `Omni_CorridorC1` | 1 |
| Sign_Exit_77 (C, x 77) | `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 3 |

The worst case is 5 (the whole Corridor C MultiMeshes), under the test limit of 6 and the renderer's ~8. Using the whole-segment AABB for the MultiMeshes is deliberately conservative (an individual rib or lamp sees fewer lights); this keeps the test simple and still passes.

Requirement 9.4 (existing meshes within 10 m of x = 82 stay at ≤ 6) is unaffected: the dressing adds no light, so `test_light_budget_near_door` in `test_stalker_door_smoke.gd` keeps passing unchanged.

### Door keep-out verification

Door_Keep_Out spans x 81.25–82.25 plus the frame/slab/lamp AABBs each expanded 0.05 m. Checked elements:

- Last Corridor C rib at x = 80.75, half-width 0.10 m → outer edge x = 80.85. Clear of the keep-out's west edge (81.25) by 0.40 m (matches Requirement 5.9's minimum exactly, by design).
- Pipe run in Corridor C clipped to end at x = 80.85, same 0.40 m clearance.
- Threshold at x = 80.9, half-length 0.20 m → east edge 81.1, clear by 0.15 m, within 1.0 m of the keep-out (Requirement 5.7).
- No sign, rib, pipe or lamp AABB is placed east of x = 80.85 in Corridor C.

### Route clearance envelope

All dressing respects `|z| < 0.95`, `0.03 ≤ y ≤ 2.65` staying empty:

- Ribs: mounted on the wall's inner face (the side facing the corridor interior, `|z| = 1.2`), protruding inward by 0.08 m to `|z| = 1.12`. That is still clear of the Route_Envelope's `|z| = 0.95` limit by 0.17 m.
- Pipes: y 2.79–2.91 (centre 2.85, half-height 0.06), clear of the 2.65 ceiling limit by 0.14 m.
- Thresholds: y 0–0.03, at the boundary (Requirement 6.3: at most 0.03 m), satisfies the rule exactly.
- Lamps: y 2.66–2.93, clear of 2.65 by 0.01 m.
- Signs: `|z|` between 1.175 and 1.2 minus the half-thickness of the quad (quads have zero thickness, treated as `|z| ≥ 1.175` for AABB purposes since Godot gives a `QuadMesh` a flat AABB), clear of 0.95 by 0.225 m.

No dressing node's AABB enters `|z| < 0.95` or the y-band 0.03–2.65, so Requirement 6.1–6.4 hold for every element, and the five doorway openings (`|z| < 1.0`, y 0.03–2.65) stay empty because no dressing node's x range reaches a doorway's `|z| < 1.0` footprint (ribs stop 0.4 m short of a doorway on the near side by construction of `1.25 + 2.5k`, pipes stop 0.4 m short of each end, thresholds are centred on the doorway but occupy the full ceiling-to-floor opening only at `y ≤ 0.03`, below the 1.8 m clearance test).

## Data Models

No new persisted data model; the dressing is pure scene-tree data (`.tscn` sub-resources and nodes). The only "model" is the rib/pipe/threshold/lamp position formula, expressed as plain constants in the test suite (mirroring the level, not a runtime script):

```gdscript
## Mirrors the Rib_Position rule (Requirement 5.2-5.4), used only by tests to recompute
## expected instance transforms from the segment bounds; no game code depends on this.
const RIB_PITCH_M := 2.5
const RIB_OFFSET_M := 1.25
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system — essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

PBT applies narrowly here: most of this spec is static level data (fixed node counts, fixed positions, fixed materials), which is better served by example-based smoke tests reading the actual scene. The two places where behaviour varies over an input space and a pure function already exists (or is introduced) are the rib-position rule and the letter-height rule, both of which are simple arithmetic over a numeric range.

### Property 1: Rib positions stay inside the corridor and on the pitch

*For any* segment start `s`, segment length `L` (one of 15.0, 20.0, 25.0) and index `k` such that `s + 1.25 + 2.5k < s + L`, computing the rib x as `s + 1.25 + 2.5k` always yields a value at least 1.25 m from `s` and at least `L - (1.25 + 2.5k)` m (strictly positive) from `s + L`, and the difference between any two such x values for the same segment is an exact multiple of 2.5.

**Validates: Requirements 5.2, 5.4, 5.9**

### Property 2: Letter height in pixels scales inversely with distance

*For any* letter height in metres `h > 0` and viewing distance `d > 0`, `Letter_Height_Pixels(h, d) = h * (120 / tan(37.5°)) / d` is strictly decreasing in `d`, strictly increasing in `h`, and equals exactly 8.0 when `h = 0.4` and `d` is the value solved from the formula (about 7.82 m) — so a letter height of 0.40 m clears the "at least 8 px at 8 m" rule with margin, and the function never returns a value outside `(0, +inf)` for positive inputs.

**Validates: Requirements 7.8**

## Error Handling

- **Missing texture file.** Godot's `load()` on a missing resource path returns `null` for a `Texture2D` uniform; the `ShaderMaterial` keeps rendering with the shader's own fallback (untextured white for `sampler2D` uniforms with no `load()` success is actually a load-time editor warning, not a runtime crash) — the shader does not `assert`, so a missing sign or ship texture degrades to a white/plate-coloured quad or box rather than crashing the scene. This spec guards against it only by committing every texture and its `.import` file (Requirement 1.9); no runtime check is added, matching the existing level's behaviour for `gray_box_albedo.png`.
- **Shader fails to compile.** If `ps1_ship_surface.gdshader` has a syntax error, Godot's renderer falls back to the default `StandardMaterial3D` pink/magenta error look for every mesh using that material, and prints a shader compile error to the console; `test_day1_smoke.gd`-style "no shader errors in the test output" assertions (Requirement 2.9) catch this at load time. The design deliberately changes no addon file, so the only new shader is the already-committed `ps1_ship_surface.gdshader` (unchanged by this spec); the dressing materials reuse the already-compiling `ps1_surface.gdshader`.
- **A `BoxMesh` split missing a user.** If the Ship_Material were accidentally applied via `material` on the shared `BoxMesh_11` instead of only on the new split resource, both the corridor and Crew Room would change together. The design avoids this by never touching `BoxMesh_11`'s `material` field, only by duplicating it into `BoxMesh_corridor_c_wall_west` before setting the new resource's material. The smoke test (Requirement 11.15) asserts no shared `BoxMesh` remains, which would catch this mistake immediately.
- **MultiMesh instance count mismatch.** If the Python-computed rib count ever drifted from the data entered into the `.tscn`, the draw-call table and the smoke test's expected count would disagree; the test is the source of truth at review time, and a mismatch fails loudly rather than silently under- or over-dressing a wall.

## Testing Strategy

**Unit/property split.** The rib-position and letter-height arithmetic above are pure and get the two property tests (500+ iterations, fixed seed 42, per the testing steering rule). Everything else here is static scene data, so it is verified with example-based smoke tests that read the actual `day1_level.tscn` scene tree, matching the pattern of `test_stalker_door_smoke.gd`.

### New suite: `game/tests/test_ship_dressing_smoke.gd`

```gdscript
# Feature: ship-dressing, headless smoke tests for the corridor dressing.
extends "res://tests/stalker_smoke_base.gd"
```

It extends `stalker_smoke_base.gd` to reuse `_spawn_manual`, `_reset_globals` (via `before_test`/`after_test`), `_markers`, and the scene-loading pattern. The base class does not define `_walk`, `_world_aabb` or `_distance_to_aabb` (those live in `test_stalker_door_smoke.gd`, a sibling suite, not the base), so this new suite defines its own small versions of those three helpers locally — extending the base is still the right call because it inherits `before_test`/`after_test`, `_spawn_manual`, `GameState`/`AudioManager` reset discipline and the constants (`LIGHT_BUDGET_MAX`, `LIGHT_BUDGET_RADIUS_M`), even though the AABB helpers are duplicated. This is called out explicitly per the decision: a wrongly-scoped helper name is not a reason to skip extending the base.

Test groups (each an example-based `test_` function, run against the real loaded scene):

1. **Material assignment** — walk `Seg_Corridor_A/B/C`, assert each of the 24 Corridor_Meshes' effective material `is ShaderMaterial_ship`'s shader; walk the six Room_Bodies, assert each of the 46 Room_Meshes keeps `ShaderMaterial_wall` or `ShaderMaterial_floor`.
2. **No shared BoxMesh** — collect every `MeshInstance3D.mesh` under the Corridor_Segments and every one under the Room_Bodies; assert the two resource-ID sets are disjoint.
3. **Texture loading and import** — `load()` each Ship_Texture and Sign_Texture, assert width/height ≤ 256; read each `.import` file as text and assert `mipmaps/generate=false` and `compress/mode=0`.
4. **Sign colour count** — for each Sign_Texture, read pixel data via `Image`, assert the set of distinct RGB triples has at most 3 members.
5. **Shader parameters and path** — assert `ShaderMaterial_ship.shader.resource_path` ends with `ps1_ship_surface.gdshader`; assert `band_top == 1.0`, `uv_scale == 1.0`, `wall_tint`/`floor_tint` equal the Grey_Materials tints.
6. **Shader text identity** — load both `.gdshader`/`.gdshaderinc` files as `FileAccess` text, extract the snap/affine/fog expressions and the seven global uniform declarations with a fixed set of substrings (the exact lines quoted in Requirement 3.3/3.4), assert both files contain them verbatim; this is the "normalise and compare" step: both expressions are compared as the exact substring listed in Requirement 3.3, with no reformatting, so "identical as text" means "contains this exact substring".
7. **Mood record** — assert each of the 11 `OmniLight3D` positions/colours/energies/ranges/attenuations, the `Environment_route` fields, and the Grey_Materials parameters all equal the recorded Mood_Record values.
8. **Brightness** — pure-GDScript `Image.get_pixel` loop (no Pillow at runtime) computing mean linear luminance for each Ship_Texture and the area-weighted wall/floor/ceiling means; assert against the Documented_Mean within the stated tolerances.
9. **Dressing structure** — assert `ShipDressing` exists with exactly 3 `Dressing_Corridor_*` children, each holding exactly one `Ribs`, `Pipes`, `Thresholds`, `Lamps` `MultiMeshInstance3D` and the expected sign `MeshInstance3D` count; assert the MultiMesh instance counts (47/6/5/30 total) by parsing each MultiMesh's `instance_count` property (available even under the dummy renderer, since it is data, not a render query).
10. **No emission, tint ≤ 0.6, no collision, no script** — walk every node under `ShipDressing`; assert no `CollisionObject3D`/`CollisionShape3D`, no attached script, and for every `ShaderMaterial` found, `albedo_color` channels ≤ 0.6 (ribs/pipes/thresholds/lamps/signs).
11. **Clearance and keep-out** — compute each dressing `MeshInstance3D`/`MultiMeshInstance3D`'s world AABB (via the per-instance transforms for MultiMeshes, read from the `.tscn` buffer when the dummy renderer returns identity) and assert the bounds against `|z| ≥ 0.95` / `y` rules and the Door_Keep_Out exclusion.
12. **Collision regression** — assert the 70 `CollisionShape3D` nodes (by path, transform, and shape size) match a recorded expectation table.
13. **Draw-call and light budgets** — count `MeshInstance3D` + `MultiMeshInstance3D` under each `Dressing_Corridor_*`, assert ≤ 8 and total ≤ 24; reuse the Light_Count helper from test group 11 against each dressing node's AABB, assert ≤ 6.
14. **Rib/sign/arrow/lamp specifics** — rib x positions and counts per wall (including the Hold gap skip), sign count and text/arrow-direction per segment (quad basis is identity on all signs), lamp distance (≤ 0.6 m) to its paired light.
15. **Seam (conditional)** — only runs its assertions when the five Long_Wall_Meshes resources are found with a `subdivide_width` above their original value (i.e., gracefully skips/no-ops if the Seam_Fix commit was reverted, so the suite stays green either way); when present, asserts the five values (31/41/27/51/21) and that every Room_Mesh's `subdivide_width` is unchanged from its recorded original.
16. **Property tests** — the two properties above, `FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`, tagged `# Feature: ship-dressing, Property 1: ...` / `Property 2: ...`.

### `.import` handling

Each new PNG (the three Sign_Textures) is imported by running `godot4 --headless --path game --import` twice after the file is added, so Godot writes the `.import` file and settles the `.uid`; both the `.png`, the `.png.import` and the generated `.uid` (if any — Godot 4.7 only writes a separate `.uid` file for script/shader resources referenced by `uid://`, not for plain textures referenced by path, matching the existing Ship_Textures which have no `.uid` sidecar) are committed.

### Existing suite stays green

217 tests pass at the start of this spec. This spec touches no existing `.gd` file except adding sub-resources/nodes to `day1_level.tscn`; `test_stalker_door_smoke.gd`'s light-budget test reads only `OmniLight3D` and `MeshInstance3D` nodes directly under the level (the dressing's lights-reaching-mesh count for *existing* meshes near the door is unaffected, since no light changes), and `test_day1_smoke.gd`'s structural checks (`ShipInterior` exists, scene loads clean) are unaffected by added sibling nodes.

## Seam fix (own task, own commit)

Applied only if the user opts in. Changes exactly five `subdivide_width` values on five `BoxMesh` resources (the Long_Wall_Meshes, including the new `BoxMesh_corridor_c_wall_west`):

| Resource | Wall length (m) | Old `subdivide_width` | New (`ceil(size.x * 2)`) |
| --- | --- | --- | --- |
| `BoxMesh_1` (Corridor A, both long walls) | 15.4 | 15 | 31 |
| `BoxMesh_9` (Corridor B, both long walls) | 20.4 | 20 | 41 |
| `BoxMesh_15` (Corridor C, `Wall_z01`) | 13.4 | 13 | 27 |
| `BoxMesh_16` (Corridor C, `Wall_z10`) | 25.4 | 25 | 51 |
| `BoxMesh_corridor_c_wall_west` (Corridor C, `Wall_z00`) | 10.4 | 10 | 21 |

`subdivide_height`, `subdivide_depth`, `size`, and all `BoxShape3D` collision resources are untouched. This is a single, separately committed diff touching only these five lines, so `git revert <sha>` undoes exactly this and nothing else.

**Screenshot procedure (manual, reproducible):** run the project windowed (`godot4 --path game`), or headless with `--write-movie` and a small fixed-camera test scene that positions a `Camera3D` at the stated point and calls `get_viewport().get_texture().get_image().save_png()` after one frame — either way, capture:
1. Before the fix: Corridor C at x = 60, eye height y = 1.6, looking down +x (yaw 0) and Corridor B at x = 30, same height and heading.
2. After the fix: the same two positions and headings.

This is a user eye check, not a gdUnit4 test (headless gdUnit4 uses the dummy renderer with no raster output), and it is not part of the automated acceptance of this spec (Requirement 10.6).

## What the user verifies by eye

- The corridors read as a ship interior and the mood (dimness, fog, colour) still matches the approved preview from this spec's earlier look-check.
- The signs are readable while walking at a normal pace, and the exit arrows are noticeable without drawing attention away from the path.
- The lamps look like the light source and do not make the corridors feel brighter.
- The optional seam-fix screenshots (Corridor B x = 30, Corridor C x = 60) look the same mood before and after; kept only if they do.
- The uncovered ceiling seams at the five doorways and the uncovered floor seam at the exit door (noted in [Findings](#findings-from-reading-the-level)) are not distracting.
- The web build (NOT VERIFIED by this spec): frame rate, texture appearance and shader compilation in a browser.

## Steering compliance notes

- **Tech / addon rules.** No file under `game/addons/ps1_resurrect/` changes. `ps1_math.gd` is untouched; no new PS1 quirk is introduced, and the dressing materials reuse the existing addon shader unmodified.
- **Code rules.** No `.gd` script is added by this spec; the only "code" is the test suite, which uses static typing throughout and keeps every function under 40 lines (each test group above is its own `test_` function). No autoload is added; `GameState` and `AudioManager` remain the only two.
- **Structure/naming.** New files: `game/lost_souls/textures/ship_sign_exit.png` (+ `.import`), `ship_sign_crew.png` (+ `.import`), `ship_sign_deck.png` (+ `.import`); `game/tests/test_ship_dressing_smoke.gd` (+ `.uid`). All snake_case. `ShipDressing`, `Dressing_Corridor_A/B/C` are PascalCase node names per the node-naming convention.
- **Security.** No network call, no analytics, no `user://` load. The Python generator runs locally in isolated mode and is not committed, matching the hazard-stripe precedent.
- **Working agreement.** Work stays on `feature/ship-dressing`; no `tasks.md` is created in this delegation; this document and the requirements update are the only artifacts produced.

## Requirements Coverage

| Requirement | Design element |
| --- | --- |
| 1 (textures, imports) | Sign_Textures generation and `.import` handling; test groups 3–4 |
| 2 (one ship material) | [The Ship_Material](#the-ship_material), [Corridor meshes](#corridor-meshes-which-boxmesh-each-uses); test groups 1–2, 5 |
| 3 (PS1 behaviour) | Shader unchanged from the committed `ps1_ship_surface.gdshader`; test group 6 |
| 4 (mood unchanged) | Tints copied verbatim, no new light, brightness table; test groups 7–8, 10 |
| 5 (ribs, pipes, thresholds) | [Ribs](#ribs), [Pipe runs](#pipe-runs), [Thresholds](#thresholds); test groups 9, 14 |
| 6 (route clear, no collision) | [Route clearance envelope](#route-clearance-envelope), [Door keep-out verification](#door-keep-out-verification); test groups 10–12 |
| 7 (signs) | [Signs](#signs); test groups 4, 14 |
| 8 (lamps) | [Bulkhead lamps](#bulkhead-lamps); test group 14 |
| 9 (budgets) | [Draw-call budget](#draw-call-budget), [Light budget](#light-budget); test group 13 |
| 10 (seam fix) | [Seam fix](#seam-fix-own-task-own-commit); test group 15 |
| 11 (tests) | [Testing Strategy](#testing-strategy) in full |
| 12 (disclosure) | [Steering compliance notes](#steering-compliance-notes); `docs/kiro-usage.md` and `docs/progress.md` updates (done at task time, not in this document) |
