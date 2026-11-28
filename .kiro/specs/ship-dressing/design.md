# Design Document

## Overview

The `ship-dressing` feature gives the three corridors of Day 1 the look of a ship's interior, and changes nothing else. It is data in `day1_level.tscn`, one new sign texture, one new test suite and a few documentation lines. No `.gd` file is written for the game, no node gets a script, and no addon file changes.

Four things happen to the level:

1. **One ship material.** A single `ShaderMaterial_ship` (the game-side `ps1_ship_surface.gdshader`) is applied to the 24 corridor meshes. Nine of the existing `BoxMesh` resources are corridor-only, so they just get the new material. One resource, `BoxMesh_11`, is shared with the Crew Room, so `Seg_Corridor_C/Wall_z00Mesh` gets its own new `BoxMesh_corridor_c_wall_west`.
2. **Dressing under one root.** A new `ShipDressing` node holds one `Dressing_Corridor_A/B/C` node per segment. Each holds four `MultiMeshInstance3D` nodes (ribs, pipes, thresholds, lamps) and, in Corridor C only, one `MeshInstance3D` sign quad (the slanted EXIT sign). The ribs, pipes, thresholds and lamps use the addon's `ps1_surface.gdshader` with new dark materials, so every PS1 quirk applies to them too.
3. **Nothing brighter.** The 11 lights, the environment, the grey materials, the tints and the fog stay as they are. The dressing has no emission and no light, and its tints are at most 0.6.
4. **A seam fix** (approved and kept by the user, commit `aed17b8`), kept apart in its own task and commit (see [Seam fix](#seam-fix-own-task-own-commit)).

The final element list, in numbers:

| Element | Corridor A | Corridor B | Corridor C | Total |
| --- | --- | --- | --- | --- |
| Ribs (instances, both walls) | 12 | 16 | 19 | 47 |
| Pipe runs (one per wall) | 2 | 2 | 2 | 6 |
| Threshold floor strips | 1 (x 15.0) | 2 (x 27.0, 47.0) | 2 (x 57.0, 80.9) | 5 |
| Ceiling header strips (same mesh as the thresholds) | 1 (x 15.0) | 2 (x 27.0, 47.0) | 1 (x 57.0) | 4 |
| Thresholds MultiMesh instances (floor strips + header strips) | 2 | 4 | 3 | 9 |
| Bulkhead lamps (6 box instances each) | 1 (x 7.5) | 2 (x 32, 42) | 2 (x 63, 77) | 5 |
| Signs (one quad, slanted 35 degrees) | 0 | 0 | 1 | 1 |
| Draw calls | 4 | 4 | 5 | 13 (budget 8 and 24) |
| Most lights reaching one dressing node | 2 | 4 | 5 | 5 (budget 6) |

### Key design decisions

1. **Visual data only.** The dressing is `MultiMeshInstance3D` and `MeshInstance3D` nodes with sub-resources. No script, no collision, no light, no group that code reads. This keeps requirement 5.8, 6.7 and 8.3 true by construction.
2. **Ribs, pipes, thresholds and lamps are MultiMeshes, one of each per segment.** A MultiMesh is one draw call however many instances it has. That gives 4 draw calls per segment before the sign, and the one sign adds 1 in Corridor C. The alternative (one `MeshInstance3D` per rib) would need 47 draw calls for the ribs alone.
3. **Lamps are boxes scaled per instance.** One unit `BoxMesh` (size 1 x 1 x 1) is scaled into a mount box, a bottom plate and four cage posts. A MultiMesh can only hold one mesh, and a unit box with six scales is the way to get a caged lamp in one draw call. The texture stretches on the scaled faces, which is acceptable because the lamp is dark and small.
4. **One sign, one quad, one texture.** The change request cut seven signs to one, so there is one texture (`exit`) and one material (`ShaderMaterial_sign_exit`). The crew and deck textures and materials are gone. An atlas is not needed, and the draw-call count is the same with or without one.
5. **The sign hangs on the z = -1.2 wall, tilted 35 degrees in the wall plane.** A `QuadMesh` faces +Z with texture u along +X. On the z = -1.2 wall the quad needs no turn to face the corridor, so a texture arrow that points right points to +X and the text reads left to right for a player walking east. On the z = +1.2 wall a quad would have to turn 180 degrees and the arrow would point west, so the +Z wall carries no sign. The sign is then rotated about the z axis (the wall normal) by `Basis(Vector3(0, 0, 1), deg_to_rad(-35.0))`. A negative angle turns it clockwise as seen from the corridor, so the east end drops, like a sign knocked loose when the ship listed. A rotation about z keeps the quad in its plane (z does not change). Requirement 7.2 is then a one-line check on the tilted basis: the world direction of local +X is `(cos 35, -sin 35, 0)`, so its x component is `cos 35 = 0.8192`, which is positive. The user first chose 7 degrees and then re-tilted to 35 degrees; 30 degrees was rejected because it left only 0.090 m of rib clearance, which breaks Requirement 7.11.
6. **Ribs and lamps use the keep-out and clearance numbers directly.** Every number comes from a rule in the requirements (0.95, 2.65, 0.03, 0.40 from the door, 0.10 between sign and rib), and the tests recompute them from the scene.
7. **MultiMesh data is read from the `.tscn` text in headless tests.** The headless runner uses the dummy renderer. The dummy renderer does not store MultiMesh instance transforms, so `get_instance_transform()` returns identity there. The tests parse the `buffer` of each `MultiMesh` sub-resource from the scene file (see [Test helpers](#test-helpers)) and, when a real renderer is present, also compare against the engine values.
8. **The seam fix is a separate commit** (`aed17b8`). The change is five numbers. The user compared the before-and-after screenshots and approved it, so it is kept.

### Findings from reading the level

These shaped the design. None needs a change outside the dressing.

- **Hold_Liner.** `SideRoom_Hold/Wall_z10Mesh` (x 63.8 to 67.2) and `Wall_z11Mesh` (x 68.8 to 72.2) stand at z -1.2 to -1.0, inside Corridor C and in front of the corridor wall. In those two x ranges the visible face on that side is the grey Hold wall at z = -1.0. So no sign goes there. The two ribs at x 65.75 and 70.75 on that wall sit inside the liner and are not visible. They are kept (the user accepted skipping only the gap), and the cost is two hidden rib instances. The -z pipe in those ranges is mostly inside the liner too: its inner face (|z| 0.98) stands 0.02 m proud of the liner face (|z| 1.00), so a thin sliver of pipe shows there. The two planes differ, so it does not flicker.
- **Coplanar floors and ceilings at doorways.** The corridor floor and the neighbouring room floor overlap by 0.4 m at each doorway (for example, A's floor reaches x 15.2 and the Atrium floor starts at x 14.8). The tops are both at y = 0, and the ceiling undersides are both at y = 3.0. Before this spec both were the same grey, so nothing showed. With a tread deck against a grey floor and a riveted ceiling against a grey ceiling, those strips can flicker (z-fighting). The Thresholds MultiMesh therefore holds two kinds of instance that share one mesh (0.40 x 0.03 x 2.0 m): five floor strips (y 0 to 0.03) and four ceiling header strips (y 2.97 to 3.00). The floor strips at x 15, 27, 47 and 57 cover the four floor overlaps at the doorway centres (the fifth floor strip, x 80.9, is the exit-doorway threshold and covers no seam). The header strips at x 15, 27, 47 and 57 cover the ceiling overlaps at the same four doorways: they hang 0.03 m below the two coplanar ceilings, so neither ceiling can flicker through them. Only |z| < 1.0 needs covering, because the doorway pillars (|z| 1.0 to 1.2) hide the rest. Still uncovered: the ceiling overlap at the exit doorway (x 82) and the floor seam at the exit door (x 81.8 to 82.2, inside the Door_Keep_Out, where there is no extra threshold). Both are recorded as known limits and as eye-check items (see [What the user verifies by eye](#what-the-user-verifies-by-eye)).
- **The sign on a wall parallel to the walking direction is foreshortened.** The camera uses the Godot default 75 degree vertical field of view on a 240 pixel high viewport, so the focal length is 120 / tan(37.5 degrees), about 156.4 pixels. The letter height is one constant, `LETTER_HEIGHT_M = 0.44`. A letter of that height is 0.44 * 156.4 / 8 = 8.60 pixels tall at 8 m and 11.47 pixels at 6 m measured straight on (the earlier 0.40 m draft gave only 7.82 pixels at 8 m and failed Requirement 7.8). But the sign lies in the wall plane, 1.2 m to the side of the centreline, so a player walking down the middle sees it at a grazing angle and the letter width (not the height) is what shrinks with distance along the corridor. The table in [Signs](#signs) gives the numbers at several distances. Text is legible as individual letters only within about 3 to 4 m of the sign along x; beyond that the yellow block and the arrow shape still read, which is enough for a wayfinding hint. This is recorded in the design, not hidden.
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
    DB --> RibsB[...]
    DC --> RibsC[...]
    DC --> SignC[Sign_Exit_77 MeshInstance3D, tilted -35 degrees]
    SegA -.shares material.-> ShipMat[ShaderMaterial_ship]
    SegB -.shares material.-> ShipMat
    SegC -.shares material.-> ShipMat
```

The dressing tree is flat on purpose: one dressing parent per segment, four MultiMeshes (and, in Corridor C only, the one sign) as its direct children, no further nesting, no scripts, no groups.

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
| `Seg_Corridor_A/FloorMesh`, `CeilingMesh` | `BoxMesh_0` | No | `BoxMesh_0` (material â†’ Ship_Material) |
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

`Room_Crew/Wall_z00Mesh` keeps `BoxMesh_11` untouched, still carrying `ShaderMaterial_wall`. After the split, `BoxMesh_11` has exactly one user (`Room_Crew/Wall_z00Mesh`) and `BoxMesh_corridor_c_wall_west` has exactly one user (`Seg_Corridor_C/Wall_z00Mesh`), satisfying Requirement 2.7 (no `BoxMesh` shared between a Corridor_Mesh and a Room_Mesh) by construction. Nine resources (`BoxMesh_0,1,2,3,8,9,14,15,16`) get a `material` edit only; one resource (`BoxMesh_11` â†’ split) is duplicated; collision shapes are untouched (they reference `BoxShape3D` resources, never `BoxMesh`).

### Ribs

A rib is a flat post: 0.20 m wide (x), 3.0 m tall (y), 0.08 m deep (z, the protrusion from the wall face). Material: `ShaderMaterial_rib` (new), addon shader, `albedo_texture = ship_rust_trim.png`, `albedo_color = Color(0.3, 0.3, 0.32, 1)` (every channel â‰¤ 0.6), `uv_scale = Vector2(1, 3)`.

Mesh: a unit `BoxMesh` (`BoxMesh_rib_unit`, size `Vector3(1, 1, 1)`) used by a `MultiMeshInstance3D` named `Ribs`, child of each segment's dressing node. Each instance transform is `Basis.scaled(Vector3(0.20, 3.0, 0.08))` with origin `(x, 1.5, -1.16)` on the z = -1.2 wall and `(x, 1.5, +1.16)` on the z = +1.2 wall. The rib centre is at |z| = 1.16 (the wall plane 1.2 minus half the rib depth 0.04), so the rib spans |z| 1.12 to 1.20: its outer face lies in the wall plane (hidden, facing the wall) and its inner face is 0.08 m out at |z| = 1.12.

Positions, generated by `segment_start + 1.25 + 2.5 * k`, kept while `k * 2.5 + 1.25 < segment_length` and skipping the Hold gap (67.2 to 68.8) on the z = -1.3 side only:

| Segment | z = -1.2 side (x) | z = +1.2 side (x) | Count |
| --- | --- | --- | --- |
| A (0â€“15) | 1.25, 3.75, 6.25, 8.75, 11.25, 13.75 | same 6 | 12 |
| B (27â€“47) | 28.25, 30.75, 33.25, 35.75, 38.25, 40.75, 43.25, 45.75 | same 8 | 16 |
| C (57â€“82) | 58.25, 60.75, 63.25, 65.75, **70.75** (68.25 skipped), 73.25, 75.75, 78.25, 80.75 (9) | 58.25 â€¦ 80.75, all 10 (no gap on this side) | 19 |

Total 47 instances, 3 `MultiMeshInstance3D` nodes (one per segment), 3 draw calls. The last rib in Corridor C is at x = 80.75; its half-width reaches x = 80.85, which is 0.40 m west of the Door_Keep_Out's west edge (x = 81.25) and 0.45 m west of the jamb (x = 81.3), exactly the 0.40 m minimum of Requirement 5.9.

### Pipe runs

One `MultiMeshInstance3D` named `Pipes` per segment, unit `BoxMesh` scaled to a 0.12 m square cross-section cylinder stand-in (a thin box reads as a pipe at this resolution and matches the "thin box mesh" budget guidance), material `ShaderMaterial_pipe` (`ship_pipe.png`, `albedo_color = Color(0.32, 0.32, 0.34, 1)`, `uv_scale = Vector2(6, 1)`). Two instances per segment (one per wall), each a long box along x:

- y = 2.85 (the run spans y 2.79 to 2.91, 0.14 m above the 2.65 ceiling-dressing floor and 0.09 m below the ceiling), z = âˆ“1.04 (the run spans |z| 0.98 to 1.10). The first draft centred the run at |z| 1.06, which put its inner face at |z| 1.00, the same plane as the `Hold_Liner` face (z = -1.0, x 63.8 to 72.2, full height). That would z-fight on the -z side of Corridor C, so every pipe in every segment now sits at |z| 1.04. Checks: the span still respects the clearance envelope (|z| < 0.95 stays empty, and 0.98 is outside it by 0.03 m); it leaves 0.02 m between its outer face (1.10) and the rib inner face (1.12); and it creates no new coplanar face (see [Coplanar faces checked](#coplanar-faces-checked)).
- Length: segment length minus 0.8 m (0.40 m clear of each end doorway pillar), centred on the segment. That gives x 0.4 to 14.6 (14.2 m) in A and x 27.4 to 46.6 (19.2 m) in B. For Corridor C the plain centred run would end at x = 81.6, only 0.35 m from the Door_Keep_Out's west edge (81.25), short of the 0.40 m minimum of Requirement 5.10, so the east end is pulled back to x = 80.85 (0.40 m clear). The run is then x 57.4 to 80.85, 23.45 m long (centre x 69.125), against a 12.5 m half-segment, still well over half the segment length (Requirement 5.5).

Total: 3 `MultiMeshInstance3D`, 3 draw calls, 6 instances.

### Thresholds

One `MultiMeshInstance3D` named `Thresholds` per segment, holding only the strips at that segment's doorways (a segment's west or east end), so no node has to parent across segments. It holds two kinds of instance that share one unit mesh and one material, so there is no extra draw call: the floor strips and the ceiling header strips. Floor strips: Corridor A holds x = 15; Corridor B holds x = 27 and 47; Corridor C holds x = 57 and 80.9 (the exit-doorway threshold sits just west of the slab, see below). Each is a box 0.40 m (x) by 0.03 m (y) by 2.0 m (z, spanning the opening), material `ShaderMaterial_trim` (`ship_rust_trim.png`, `albedo_color = Color(0.32, 0.26, 0.2, 1)`), centred at y = 0.015 (top at 0.03 m, within the â‰¤ 0.03 m floor limit). The header strips are the same size and material, centred at y = 2.985 (y 2.97 to 3.00): A holds x = 15, B holds x = 27 and 47, C holds x = 57. Their purpose is to cover the coplanar ceiling overlaps at those four doorways (see Findings). There is no header strip at x = 82.

The exit-door threshold is centred at x = 80.9 (not 82.0), because Requirement 5.7 requires it west of the Door_Keep_Out (x â‰¥ 81.25) and within 1.0 m of it: 80.9 + 0.2 (half-length) = 81.1, which is 0.15 m clear of the keep-out and 0.9 m from its edge, inside the 1.0 m bound.

Total: 3 `MultiMeshInstance3D` (one per segment's dressing node), 3 draw calls, 9 instances: 5 floor strips (1, 2, 2) and 4 header strips (1, 2, 1), so 2, 4 and 3 instances per segment. The header strips lie at y 2.97 to 3.00, above the 2.65 route-envelope ceiling (Requirement 6.2), and inside the doorway openings only above the 2.65 clearance height, so the openings stay clear (Requirement 6.5). Because the Thresholds node now spans y 0 to 3.0, the clearance tests evaluate each instance separately (a floor strip and a header strip are classified by their own y range), while the light count uses the AABB of all instances.

### Bulkhead lamps

One `MultiMeshInstance3D` named `Lamps` per segment that has a corridor light (A, B, C all do), unit `BoxMesh` with six per-instance transforms (mount box + bottom plate + 4 posts) **per lamp position**, so a segment with two lamp positions (B, C) has 12 MultiMesh instances, still one draw call. Material `ShaderMaterial_lamp` (addon shader, no texture, `albedo_texture` left at the engine default white 1x1, `albedo_color = Color(0.22, 0.22, 0.24, 1)`, dark, no emission).

Shape per lamp position (the five corridor lights sit at y = 2.5, z = 0), with `lx` the lamp x:

| Part | Size (x, y, z) | y range | Position | Instances |
| --- | --- | --- | --- | --- |
| Mount box | 0.26 x 0.10 x 0.26 | 2.90 to 3.00 | centre `(lx, 2.95, 0)` | 1 |
| Cage posts | 0.02 x 0.16 x 0.02 | 2.74 to 2.90 | centres `(lx Â± 0.12, 2.82, Â±0.12)` | 4 |
| Bottom plate | 0.30 x 0.02 x 0.30 | 2.72 to 2.74 | centre `(lx, 2.73, 0)` | 1 |

The mount box top is flush with the ceiling underside (y 3.00), the posts stand between the plate and the mount box with no gap and no overlap (0.16 m = 2.90 - 2.74), and the plate sits on the posts (2.74). The whole lamp AABB is y 2.72 to 3.00, x `lx Â± 0.15`, z -0.15 to 0.15. Each lamp is 6 boxes, so 5 lamps are 30 instances. The posts sit at Â±0.12 with width 0.02 (span 0.11 to 0.13), fully under the 0.26 mount box (half-width 0.13) and on the 0.30 plate (half-width 0.15).

Clearance check: the lamp AABB starts at y = 2.72, which satisfies the ceiling-dressing rule y â‰¥ 2.65 (Requirement 6.2, 8.4) with 0.07 m to spare. The light is at y = 2.5, so the distance from the paired light to the plate underside (the closest point of the lamp AABB, same x and z) is 2.72 - 2.5 = 0.22 m, well inside the 0.6 m rule of Requirement 8.2.

Lamp x positions: 7.5 (A), 32 and 42 (B), 63 and 77 (C) â€” exactly the five corridor `Existing_Lights`. 6 instances per position Ã— 5 positions = 30 instances, 3 `MultiMeshInstance3D` (one per segment), 3 draw calls.

### Signs

One `Texture2D` resource (`ship_sign_exit.png`, 32 x 12 px, nearest filtering, no mipmaps, generated by a throwaway Python script that is not committed and repacked in commit `7f824e9` with 1 px gaps, 2 px margins and a full arrow) shown by a `QuadMesh` whose size is set from `LETTER_HEIGHT_M = 0.44` (see Mount below), so the 32:12 aspect keeps texels square. The sign is one `MeshInstance3D`, `Sign_Exit_77`, material `ShaderMaterial_sign_exit` (addon shader, `use_vertex_color=false`, `albedo_color=Color(0.6,0.6,0.6,1)`, satisfying the 0.6 tint rule even though the texture already carries the brightness). The change request removed the other six signs (`Sign_Exit_05`, `Sign_Exit_12`, `Sign_Exit_37`, `Sign_Crew_44`, `Sign_Crew_59`, `Sign_Deck_62`), `ShaderMaterial_sign_crew`, `ShaderMaterial_sign_deck` and the crew and deck textures.

Mount: the sign is on the z = -1.2 long wall, quad centred at (77.0, 1.6, -1.175) (0.025 m in front of the wall's -1.2 face, inside the 0.01 to 0.05 m rule). A `QuadMesh` faces +Z, matching the wall's outward normal at z = -1.2. Letters are 7 px tall in a 12 px texture, so the quad height is `LETTER_HEIGHT_M * 12 / 7` = 0.7543 m and its width (32:12 aspect) is `LETTER_HEIGHT_M * 32 / 7` = 2.0114 m: about 2.01 x 0.75 m, which is the quad's own size and inside the 2.1 x 0.8 m limit of Requirement 7.7. The `QuadMesh` `size` is set to `Vector2(2.0114, 0.7543)` and the node has no scale. One texel is `0.44 / 7` = 0.0629 m, and a letter is 0.44 m tall, so Letter_Height_Pixels is 0.44 * 156.4 / 8 = 8.60 at 8 m (Requirement 7.8).

**Tilt (change request).** The node transform basis is `Basis(Vector3(0, 0, 1), deg_to_rad(-35.0))`: a rotation about the z axis, which is the wall normal, so the quad stays in its plane (z stays -1.175). The negative angle lowers the east end, like a sign knocked loose when the ship listed. The numbers, with the rounded 2.01 x 0.75 m sizes in brackets:

| Quantity | Value |
| --- | --- |
| Tilted_AABB width | `2.0114 * cos 35 + 0.7543 * sin 35` = 2.080 m, at most 2.1 m |
| Tilted_AABB x span | 77.0 +/- 1.040 = 75.960 to 78.040 |
| Tilted_AABB y span | 1.6 +/- 0.886 = about 0.714 to 2.486 (a vertical span of about 1.77 m; the centre stays at y 1.6, above the floor and below the pipe runs at y 2.79 and the 2.65 ceiling limit) |
| Free gap between the ribs at x 75.75 and 78.25 | 2.50 - 0.20 = 2.30 m (rib edges at x 75.85 and 78.15) |
| Clearance from the tilted AABB to each rib edge | (2.30 - 2.080) / 2 = about 0.110 m, at least 0.10 m |
| World direction of the texture arrow (local +X) | `(cos 35, -sin 35, 0)` = (0.8192, -0.5736, 0), so the x component is positive |

**Subdivision.** The sign `QuadMesh` sets `subdivide_width = 8` and `subdivide_depth = 1` (a `QuadMesh` uses the `PlaneMesh` subdivision properties, and its second axis is called depth). That gives 9 x 2 cells, each about 0.22 m wide, and 30 vertices. The affine UV interpolation (a PS1 quirk that stays on) then runs over short spans, so the letters do not bend at grazing angles. It is one surface, so the draw calls do not change.

Final sign set (1 sign):

| Segment | x | Texture | Text / arrow | Notes |
| --- | --- | --- | --- | --- |
| C | 77.0 | `ship_sign_exit.png` | `EXIT >` | The Exit_Arrow, x between 74 and 80 (Requirement 7.3), centred between the ribs at 75.75 and 78.25, tilted -35 degrees (Requirement 7.5) |

The sign stands on the z = -1.2 wall of Corridor C where `Seg_Corridor_C/Wall_z01Mesh` (13.4 m, east of the side-room gap, from x 68.8) covers the wall (the Hold_Liner ends at x 72.2 and the sign starts at x 75.960). The smoke test computes the rib clearance from the tilted AABB instead of assuming it. The sign is outside the Corridor C gap (67.2 to 68.8) and the Hold_Liner range (63.8 to 72.2), and ends 3.2 m west of the Door_Keep_Out.

Texture facts (Python, Pillow + numpy, run with `python.exe -I`): the glyphs are hand-drawn pixel rows (`#` = paint, `.` = background) blitted onto a 32x12 plate-coloured canvas. Measured on the committed PNG: 2 colours, mean linear albedo 0.099, so at most 3 colours and at most 0.2 (Requirement 7.9). Paint colour: yellow `(224,184,64)` on a dark plate `(36,44,58)`.

**Readable range** (Requirement 7.13), computed from the 75-degree-FOV, 240 px viewport and the one constant `LETTER_HEIGHT_M = 0.44`. Letter height in pixels is `0.44 * 156.4 / d` (68.8 / d). Letter width at a grazing angle is `156.4 * 1.2 * w / (d * (d + w))` with the letter width `w` = 5 texels = 0.314 m, the 1.2 m lateral offset and `d` the distance along x to the letter:

| Distance along x from the sign | Letter height (px, straight-on) | Letter width (px, grazing, 1.2 m lateral) | Reading |
| --- | --- | --- | --- |
| 2 m | 34.4 | 12.7 | Fully legible |
| 3 m | 22.9 | 5.9 | Legible |
| 4 m | 17.2 | 3.4 | Legible with effort |
| 6 m | 11.5 | 1.6 | Letters blur; shape and colour still read |
| 8 m | 8.6 | 0.9 | Letters unreadable; yellow block and arrow shape read; about 46% fogged |
| 12 m | 5.7 | 0.4 | About 77% fogged, faint |
| â‰¥ 15 m | â€” | â€” | Fully fogged, invisible |

### Node tree additions

```
ShipInterior (existing)
â””â”€â”€ ShipDressing (new Node3D)
    â”œâ”€â”€ Dressing_Corridor_A (Node3D)
    â”‚   â”œâ”€â”€ Ribs (MultiMeshInstance3D, 12 instances)
    â”‚   â”œâ”€â”€ Pipes (MultiMeshInstance3D, 2 instances)
    â”‚   â”œâ”€â”€ Thresholds (MultiMeshInstance3D, 2 instances: 1 floor strip, 1 header strip)
    â”‚   â””â”€â”€ Lamps (MultiMeshInstance3D, 6 instances)
    â”œâ”€â”€ Dressing_Corridor_B (Node3D)
    â”‚   â””â”€â”€ Ribs (16 instances) / Pipes (2) / Thresholds (4) / Lamps (12)
    â””â”€â”€ Dressing_Corridor_C (Node3D)
        â”œâ”€â”€ Ribs (19 instances) / Pipes (2) / Thresholds (3) / Lamps (12)
        â””â”€â”€ Sign_Exit_77 (MeshInstance3D, tilted -35 degrees about z)
```

No script, no group, on any node under `ShipDressing`. `ShipDressing` itself is a plain `Node3D` with no script.

### Draw-call budget

| Segment | Ribs | Pipes | Thresholds | Lamps | Signs | Total |
| --- | --- | --- | --- | --- | --- | --- |
| A | 1 | 1 | 1 | 1 | 0 | 4 |
| B | 1 | 1 | 1 | 1 | 0 | 4 |
| C | 1 | 1 | 1 | 1 | 1 | 5 |
| **Total** | 3 | 3 | 3 | 3 | 1 | **13** |

13 â‰¤ 24 (Requirement 9.1 total) and each segment â‰¤ 8 (4, 4, 5). Each of ribs/pipes/thresholds (floor strips and header strips together)/lamps is one `MultiMeshInstance3D` per segment (Requirement 9.2 for ribs, and the same pattern for the rest keeps the budget).

### Light budget

Using the stalker design's method (count `OmniLight3D` nodes whose `omni_range` is at least the distance to the closest point of the world AABB), applied to the AABB of all instances of each MultiMesh and to each sign's own AABB. The lights are: `Omni_CorridorA` x 7.5, `Omni_AtriumW` x 18 (range 8), `Omni_AtriumE` x 24 (range 8), `Omni_CorridorB1` x 32, `Omni_CorridorB2` x 42, `Omni_Crew` x 52, `Omni_CorridorC1` x 63, `Omni_CorridorC2` x 77, `Omni_Exit` x 86 (range 8) and `DoorLamp` at (81.4, 2.6, 0) (range 5); the others have range 9 and `Omni_ClueLamp` (range 3, x 52, z -3.3) reaches nothing in the corridors.

| Dressing node | AABB x range | Lights that reach it | Count |
| --- | --- | --- | --- |
| A Ribs | 1.15 to 13.85 | `Omni_CorridorA`, `Omni_AtriumW` | 2 |
| A Pipes | 0.4 to 14.6 | `Omni_CorridorA`, `Omni_AtriumW` | 2 |
| A Thresholds (floor + header) | 14.8 to 15.2, y 0 to 3.0 | `Omni_CorridorA`, `Omni_AtriumW` (`Omni_AtriumE` is 8.8 m away, range 8) | 2 |
| A Lamps | 7.35 to 7.65 | `Omni_CorridorA` | 1 |
| B Ribs | 28.15 to 45.85 | `Omni_AtriumE`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_Crew` | 4 |
| B Pipes | 27.4 to 46.6 | `Omni_AtriumE`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_Crew` | 4 |
| B Thresholds (floor + header) | 26.8 to 47.2, y 0 to 3.0 | `Omni_AtriumE`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_Crew` | 4 |
| B Lamps | 31.85 to 42.15 | `Omni_AtriumE` (7.85 m), `Omni_CorridorB1`, `Omni_CorridorB2` | 3 |
| C Ribs | 58.15 to 80.85 | `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 5 |
| C Pipes | 57.4 to 80.85 | `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 5 |
| C Thresholds (floor + header) | 56.8 to 81.1, y 0 to 3.0 | `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `DoorLamp` | 5 |
| C Lamps | 62.85 to 77.15 | `Omni_CorridorC1`, `Omni_CorridorC2`, `DoorLamp` | 3 |
| Sign_Exit_77 (C, tilted AABB x 75.96 to 78.04, y 0.71 to 2.49) | | `Omni_CorridorC2`, `DoorLamp` (`Omni_Exit` is 8.06 m away, range 8) | 2 |

The worst case is 5 (the Corridor C ribs, pipes and thresholds), under the test limit of 6 and the renderer's ~8. The per-segment maxima are 2 (A), 4 (B) and 5 (C). The table uses the real instance AABBs (a rib or a lamp group sees fewer lights than a whole segment); the one near miss (the `Omni_Exit` to Sign_Exit_77 distance of 8.06 m against a range of 8) is close to its range, so the test computes the count instead of hard-coding it, and the limit of 6 absorbs a miss either way.

Requirement 9.4 (existing meshes within 10 m of x = 82 stay at â‰¤ 6) is unaffected: the dressing adds no light, so `test_light_budget_near_door` in `test_stalker_door_smoke.gd` keeps passing unchanged.

### Door keep-out verification

Door_Keep_Out spans x 81.25â€“82.25 plus the frame/slab/lamp AABBs each expanded 0.05 m. Checked elements:

- Last Corridor C rib at x = 80.75, half-width 0.10 m â†’ outer edge x = 80.85. Clear of the keep-out's west edge (81.25) by 0.40 m (matches Requirement 5.9's minimum exactly, by design).
- Pipe run in Corridor C clipped to end at x = 80.85, same 0.40 m clearance.
- Threshold at x = 80.9, half-length 0.20 m â†’ east edge 81.1, clear by 0.15 m, within 1.0 m of the keep-out (Requirement 5.7).
- No sign, rib, pipe or lamp AABB is placed east of x = 80.85 in Corridor C.

### Route clearance envelope

All dressing respects `|z| < 0.95`, `0.03 â‰¤ y â‰¤ 2.65` staying empty:

- Ribs: mounted on the wall's inner face (the side facing the corridor interior, `|z| = 1.2`), protruding inward by 0.08 m to `|z| = 1.12`. That is still clear of the Route_Envelope's `|z| = 0.95` limit by 0.17 m.
- Pipes: y 2.79â€“2.91 (centre 2.85, half-height 0.06), clear of the 2.65 ceiling limit by 0.14 m, at |z| 0.98 to 1.10, clear of the |z| 0.95 envelope by 0.03 m.
- Threshold floor strips: y 0â€“0.03, at the boundary (Requirement 6.3: at most 0.03 m), satisfies the rule exactly. Ceiling header strips: y 2.97â€“3.00, above the 2.65 ceiling limit by 0.32 m (Requirement 6.2), so they stay out of the Route_Envelope and out of the doorway clearance (y 0.03 to 2.65).
- Lamps: y 2.72â€“3.00, clear of 2.65 by 0.07 m; the paired light (y 2.5) is 0.22 m below the plate underside.
- Sign: the quad stays in the z = -1.175 plane after the tilt (a rotation about z does not change z), so `|z|` is 1.175, which is clear of 0.95 by 0.225 m. The tilted AABB spans y 0.714 to 2.486 and x 75.960 to 78.040, so it never reaches the doorway clearance height (2.65) or the Door_Keep_Out (x 81.25 and up). The smoke test computes this AABB from the node transform and the quad size.

No dressing instance's AABB enters `|z| < 0.95` or the y-band 0.03â€“2.65, so Requirement 6.1â€“6.4 hold for every element (the clearance tests classify each MultiMesh instance by its own box). The five doorway openings (`|z| < 1.0`, y 0.03â€“2.65) stay empty: ribs stop 0.4 m short of a doorway on the near side by construction of `1.25 + 2.5k`, pipes stop 0.4 m short of each end, the floor strips occupy only y â‰¤ 0.03 and the header strips only y â‰¥ 2.97, both outside the 0.03â€“2.65 clearance test.

### Coplanar faces checked

A face is a problem only if two visible faces share a plane and overlap in area, because they then z-fight. After the fixes, these coplanar pairs were checked:

| Plane | Faces | Result |
| --- | --- | --- |
| z = -1.0 (Hold_Liner face, x 63.8 to 72.2) | Pipe inner face (now at abs z 0.98) | Not coplanar, 0.02 m apart (was coplanar at 1.00 before the fix) |
| abs z = 1.0 (pillar inner faces, door jambs) | Pipe inner face 0.98 | Not coplanar, 0.02 m apart, and the pipe ends 0.2 m or more from each pillar in x |
| abs z = 1.2 (wall plane) | Rib outer face | Coplanar but facing the wall (back-facing from the corridor), so culled |
| abs z = 1.12 (rib inner face) | Pipe outer face 1.10 | Not coplanar, 0.02 m apart |
| y = 3.0 (ceiling underside) | Lamp mount box top, header strip top | Both face up (back-facing from below), so culled |
| y = 2.97 | Header strip underside | The only visible face in that plane; it covers the coplanar ceiling overlaps |
| y = 0 and y = 0.03 | Rib and floor strip bottoms (face down), floor strip tops | Bottoms are culled; the strip top stands 0.03 m above both overlapping floors |
| z = Â±1.0 (pillar inner faces) | Floor and header strip ends (z Â±1.0) | Strip end faces point toward the pillar, pillar faces point toward the corridor, so one is always back-facing |
| y = 2.91 and 2.79 (pipe top and bottom) | Nothing else in those planes | No other face there |
| y = 2.90, 2.74 (lamp parts) | Post top and mount box bottom, post bottom and plate top | Each pair is in contact, hidden inside the lamp |

Remaining eye-check items: the exit-doorway ceiling overlap (x 82), the exit-door floor seam (x 81.8 to 82.2) and the 0.02 m pipe sliver in front of the Hold_Liner.

## Data Models

No new persisted data model; the dressing is pure scene-tree data (`.tscn` sub-resources and nodes). The only "model" is the rib/pipe/threshold/lamp position formula, expressed as plain constants in the test suite (mirroring the level, not a runtime script):

```gdscript
## Mirrors the Rib_Position rule (Requirement 5.2-5.4), used only by tests to recompute
## expected instance transforms from the segment bounds; no game code depends on this.
const RIB_PITCH_M := 2.5
const RIB_OFFSET_M := 1.25

## The one letter-height constant. Quad size, pixel table and Property 2 all derive from it.
const LETTER_HEIGHT_M := 0.44
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system â€” essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

PBT applies narrowly here: most of this spec is static level data (fixed node counts, fixed positions, fixed materials), which is better served by example-based smoke tests reading the actual scene. The two places where behaviour varies over an input space and a pure function already exists (or is introduced) are the rib-position rule and the letter-height rule, both of which are simple arithmetic over a numeric range.

### Property 1: Rib positions stay inside the corridor and on the pitch

*For any* segment start `s`, segment length `L` (one of 15.0, 20.0, 25.0) and index `k` such that `s + 1.25 + 2.5k < s + L`, computing the rib x as `s + 1.25 + 2.5k` always yields a value at least 1.25 m from `s` and at least `L - (1.25 + 2.5k)` m (strictly positive) from `s + L`, and the difference between any two such x values for the same segment is an exact multiple of 2.5.

**Validates: Requirements 5.2, 5.4, 5.9**

### Property 2: Letter height in pixels scales inversely with distance

*For any* letter height in metres `h > 0` and viewing distance `d > 0`, `Letter_Height_Pixels(h, d) = h * (120 / tan(37.5Â°)) / d` is strictly decreasing in `d`, strictly increasing in `h`, and positive. In particular, *for any* distance `d` in `(0, 8]`, `Letter_Height_Pixels(LETTER_HEIGHT_M, d) â‰¥ 8.0`, with the value 8.60 at `d = 8` (a 0.44 m letter clears the "at least 8 px at 8 m" rule by 0.60 px; the earlier 0.40 m letter gave 7.82 px and did not). The quad size derived from the constant (`LETTER_HEIGHT_M * 32 / 7` by `LETTER_HEIGHT_M * 12 / 7`) stays within 2.1 x 0.8 m.

**Validates: Requirements 7.8**

## Error Handling

- **Missing texture file.** Godot's `load()` on a missing resource path returns `null` for a `Texture2D` uniform; the `ShaderMaterial` keeps rendering with the shader's own fallback (untextured white for `sampler2D` uniforms with no `load()` success is actually a load-time editor warning, not a runtime crash) â€” the shader does not `assert`, so a missing sign or ship texture degrades to a white/plate-coloured quad or box rather than crashing the scene. This spec guards against it only by committing every texture and its `.import` file (Requirement 1.9); no runtime check is added, matching the existing level's behaviour for `gray_box_albedo.png`.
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

It extends `stalker_smoke_base.gd` to reuse `_spawn_manual`, `_reset_globals` (via `before_test`/`after_test`), `_markers`, and the scene-loading pattern. The base class does not define `_walk`, `_world_aabb` or `_distance_to_aabb` (those live in `test_stalker_door_smoke.gd`, a sibling suite, not the base), so this new suite defines its own small versions of those three helpers locally â€” extending the base is still the right call because it inherits `before_test`/`after_test`, `_spawn_manual`, `GameState`/`AudioManager` reset discipline and the constants (`LIGHT_BUDGET_MAX`, `LIGHT_BUDGET_RADIUS_M`), even though the AABB helpers are duplicated. This is called out explicitly per the decision: a wrongly-scoped helper name is not a reason to skip extending the base.

Test groups (each an example-based `test_` function, run against the real loaded scene):

1. **Material assignment** â€” walk `Seg_Corridor_A/B/C`, assert each of the 24 Corridor_Meshes' effective material `is ShaderMaterial_ship`'s shader; walk the six Room_Bodies, assert each of the 46 Room_Meshes keeps `ShaderMaterial_wall` or `ShaderMaterial_floor`.
2. **No shared BoxMesh** â€” collect every `MeshInstance3D.mesh` under the Corridor_Segments and every one under the Room_Bodies; assert the two resource-ID sets are disjoint.
3. **Texture loading and import** â€” `load()` each Ship_Texture and the Sign_Texture, assert width/height â‰¤ 256; read each `.import` file as text and assert `mipmaps/generate=false` and `compress/mode=0`.
4. **Sign colour count** â€” for the Sign_Texture (ship_sign_exit.png only), read pixel data via `Image`, assert the set of distinct RGB triples has at most 3 members. A second check asserts that `ship_sign_crew.png` and `ship_sign_deck.png` and their `.import` files no longer exist.
5. **Shader parameters and path** â€” assert `ShaderMaterial_ship.shader.resource_path` ends with `ps1_ship_surface.gdshader`; assert `band_top == 1.0`, `uv_scale == 1.0`, `wall_tint`/`floor_tint` equal the Grey_Materials tints.
6. **Shader text identity** â€” load both `.gdshader`/`.gdshaderinc` files as `FileAccess` text, extract the snap/affine/fog expressions and the seven global uniform declarations with a fixed set of substrings (the exact lines quoted in Requirement 3.3/3.4), assert both files contain them verbatim; this is the "normalise and compare" step: both expressions are compared as the exact substring listed in Requirement 3.3, with no reformatting, so "identical as text" means "contains this exact substring".
7. **Mood record** â€” assert each of the 11 `OmniLight3D` positions/colours/energies/ranges/attenuations, the `Environment_route` fields, and the Grey_Materials parameters all equal the recorded Mood_Record values.
8. **Brightness** â€” pure-GDScript `Image.get_pixel` loop (no Pillow at runtime) computing mean linear luminance for each Ship_Texture and the area-weighted wall/floor/ceiling means; assert against the Documented_Mean within the stated tolerances.
9. **Dressing structure** â€” assert `ShipDressing` exists with exactly 3 `Dressing_Corridor_*` children, each holding exactly one `Ribs`, `Pipes`, `Thresholds`, `Lamps` `MultiMeshInstance3D` and the expected sign `MeshInstance3D` count (0 in A and B, 1 in C); assert the MultiMesh instance counts (47/6/9/30 total: ribs/pipes/thresholds including header strips/lamps) by parsing each MultiMesh's `instance_count` property (available even under the dummy renderer, since it is data, not a render query).
10. **No emission, tint â‰¤ 0.6, no collision, no script** â€” walk every node under `ShipDressing`; assert no `CollisionObject3D`/`CollisionShape3D`, no attached script, and for every `ShaderMaterial` found, `albedo_color` channels â‰¤ 0.6 (ribs/pipes/thresholds/lamps/signs).
11. **Clearance and keep-out** â€” compute each dressing `MeshInstance3D`/`MultiMeshInstance3D`'s world AABB (via the per-instance transforms for MultiMeshes, read from the `.tscn` buffer when the dummy renderer returns identity) and assert the bounds against `|z| â‰¥ 0.95` / `y` rules and the Door_Keep_Out exclusion.
12. **Collision regression** â€” assert the 70 `CollisionShape3D` nodes (by path, transform, and shape size) match a recorded expectation table.
13. **Draw-call and light budgets** â€” count `MeshInstance3D` + `MultiMeshInstance3D` under each `Dressing_Corridor_*`, assert â‰¤ 8 per segment and total â‰¤ 24 (expected 4, 4, 5 and 13); reuse the Light_Count helper from test group 11 against each dressing node's AABB, assert â‰¤ 6.
14. **Rib/pipe/threshold/sign/arrow/lamp specifics** â€” rib x positions and counts per wall (including the Hold gap skip) and rib centre |z| 1.16; pipe centre |z| 1.04 and x spans (0.4 to 14.6, 27.4 to 46.6, 57.4 to 80.85) with no overlap of the rib inner face (|z| 1.12); five floor strips (y 0 to 0.03) at x 15, 27, 47, 57, 80.9 and four header strips (y 2.97 to 3.00) at x 15, 27, 47, 57, each 0.40 x 0.03 x 2.0; exactly one sign (`Sign_Exit_77`, x 77, y 1.6, z -1.175) and none of the six removed names; the sign basis is a rotation about z of -35 degrees (within 0.5 degrees, east end lower) and its arrow's world x component is positive (this replaces the old check that every sign basis is the identity); the tilted AABB is at most 2.1 m wide and at least 0.10 m clear of every rib; lamp AABB y 2.72 to 3.00 and distance (â‰¤ 0.6 m, expected 0.22 m) to its paired light.
15. **Sign meshes** â€” the Sign mesh is a `QuadMesh` with `size` equal to `Vector2(LETTER_HEIGHT_M * 32 / 7, LETTER_HEIGHT_M * 12 / 7)` within 0.01 m (at most 2.1 x 0.8 m), `subdivide_width` at least 8 (set to 8), and the Letter_Height_Pixels of `LETTER_HEIGHT_M` at 8 m is at least 8.
16. **Seam** â€” the Seam_Fix is kept (the user approved it), so the test always asserts the five values (31/41/27/51/21) and that every Room_Mesh's `subdivide_width` is unchanged from its recorded original.
17. **Property tests** â€” the two properties above, `FUZZER_SEED := 42`, `FUZZER_ITERATIONS := 500`, tagged `# Feature: ship-dressing, Property 1: ...` / `Property 2: ...`.

### `.import` handling

The one new PNG (the Sign_Texture) is imported by running `godot4 --headless --path game --import` twice after the file is added, so Godot writes the `.import` file and settles the `.uid`; both the `.png`, the `.png.import` and the generated `.uid` (if any â€” Godot 4.7 only writes a separate `.uid` file for script/shader resources referenced by `uid://`, not for plain textures referenced by path, matching the existing Ship_Textures which have no `.uid` sidecar) are committed.

### Existing suite stays green

217 tests pass at the start of this spec. This spec touches no existing `.gd` file except adding sub-resources/nodes to `day1_level.tscn`; `test_stalker_door_smoke.gd`'s light-budget test reads only `OmniLight3D` and `MeshInstance3D` nodes directly under the level (the dressing's lights-reaching-mesh count for *existing* meshes near the door is unaffected, since no light changes), and `test_day1_smoke.gd`'s structural checks (`ShipInterior` exists, scene loads clean) are unaffected by added sibling nodes.

## Seam fix (own task, own commit)

Approved and kept by the user (commit `aed17b8`) after the user compared the before-and-after screenshots. Changes exactly five `subdivide_width` values on five `BoxMesh` resources (the Long_Wall_Meshes, including the new `BoxMesh_corridor_c_wall_west`):

| Resource | Wall length (m) | Old `subdivide_width` | New (`ceil(size.x * 2)`) |
| --- | --- | --- | --- |
| `BoxMesh_1` (Corridor A, both long walls) | 15.4 | 15 | 31 |
| `BoxMesh_9` (Corridor B, both long walls) | 20.4 | 20 | 41 |
| `BoxMesh_15` (Corridor C, `Wall_z01`) | 13.4 | 13 | 27 |
| `BoxMesh_16` (Corridor C, `Wall_z10`) | 25.4 | 25 | 51 |
| `BoxMesh_corridor_c_wall_west` (Corridor C, `Wall_z00`) | 10.4 | 10 | 21 |

`subdivide_height`, `subdivide_depth`, `size`, and all `BoxShape3D` collision resources are untouched. This is a single, separately committed diff touching only these five lines.

**Screenshot procedure (manual, reproducible):** run the project windowed (`godot4 --path game`), or headless with `--write-movie` and a small fixed-camera test scene that positions a `Camera3D` at the stated point and calls `get_viewport().get_texture().get_image().save_png()` after one frame â€” either way, capture:
1. Before the fix: Corridor C at x = 60, eye height y = 1.6, looking down +x (yaw 0) and Corridor B at x = 30, same height and heading.
2. After the fix: the same two positions and headings.

This is a user eye check, not a gdUnit4 test (headless gdUnit4 uses the dummy renderer with no raster output), and it is not part of the automated acceptance of this spec (Requirement 10.6).

## What the user verifies by eye

- The corridors read as a ship interior and the mood (dimness, fog, colour) still matches the approved preview from this spec's earlier look-check.
- The slanted EXIT sign reads as a sign knocked loose by the list (not as a mistake), is readable while walking at a normal pace, and its arrow is noticeable without drawing attention away from the path.
- The lamps look like the light source and do not make the corridors feel brighter.
- The seam-fix screenshots (Corridor B x = 30, Corridor C x = 60) look the same mood before and after (the user did this comparison and approved the fix, so it is kept).
- The uncovered ceiling overlap at the exit doorway (x 82), the uncovered floor seam at the exit door (x 81.8 to 82.2) and the 0.02 m pipe sliver in front of the Hold_Liner (noted in [Findings](#findings-from-reading-the-level)) are not distracting, and the header strips and floor strips show no flicker at x 15, 27, 47 and 57.
- The lamp cages look attached to their mount boxes (the posts touch the box along its bottom edge only).
- The web build (NOT VERIFIED by this spec): frame rate, texture appearance and shader compilation in a browser.

## Steering compliance notes

- **Tech / addon rules.** No file under `game/addons/ps1_resurrect/` changes. `ps1_math.gd` is untouched; no new PS1 quirk is introduced, and the dressing materials reuse the existing addon shader unmodified.
- **Code rules.** No `.gd` script is added by this spec; the only "code" is the test suite, which uses static typing throughout and keeps every function under 40 lines (each test group above is its own `test_` function). No autoload is added; `GameState` and `AudioManager` remain the only two.
- **Structure/naming.** New files: `game/lost_souls/textures/ship_sign_exit.png` (+ `.import`) (the crew and deck sign PNGs and their `.import` files are deleted by the change request); `game/tests/test_ship_dressing_smoke.gd` (+ `.uid`). All snake_case. `ShipDressing`, `Dressing_Corridor_A/B/C` are PascalCase node names per the node-naming convention.
- **Security.** No network call, no analytics, no `user://` load. The Python generator runs locally in isolated mode and is not committed, matching the hazard-stripe precedent.
- **Working agreement.** Work stays on `feature/ship-dressing`; the implementation plan is in `tasks.md` in this folder.

## Requirements Coverage

| Requirement | Design element |
| --- | --- |
| 1 (textures, imports) | Sign_Texture generation and `.import` handling; test groups 3â€“4 |
| 2 (one ship material) | [The Ship_Material](#the-ship_material), [Corridor meshes](#corridor-meshes-which-boxmesh-each-uses); test groups 1â€“2, 5 |
| 3 (PS1 behaviour) | Shader unchanged from the committed `ps1_ship_surface.gdshader`; test group 6 |
| 4 (mood unchanged) | Tints copied verbatim, no new light, brightness table; test groups 7â€“8, 10 |
| 5 (ribs, pipes, thresholds, header strips) | [Ribs](#ribs), [Pipe runs](#pipe-runs), [Thresholds](#thresholds); test groups 9, 14 |
| 6 (route clear, no collision) | [Route clearance envelope](#route-clearance-envelope), [Door keep-out verification](#door-keep-out-verification); test groups 10â€“12 |
| 7 (the one slanted sign) | [Signs](#signs); test groups 4, 14, 15 |
| 8 (lamps) | [Bulkhead lamps](#bulkhead-lamps); test group 14 |
| 9 (budgets) | [Draw-call budget](#draw-call-budget), [Light budget](#light-budget); test group 13 |
| 10 (seam fix) | [Seam fix](#seam-fix-own-task-own-commit); test group 16 |
| 11 (tests) | [Testing Strategy](#testing-strategy) in full |
| 12 (disclosure) | [Steering compliance notes](#steering-compliance-notes); `docs/kiro-usage.md` and `docs/progress.md` updates (done at task time, not in this document) |
