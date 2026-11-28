# Requirements Document

## Introduction

The `ship-dressing` feature gives the three long corridors of Day 1 in *Atlantis: Lost Souls* the look of a ship's interior. Today every wall, floor and ceiling in the level is the same grey-box texture. This spec covers the corridors only. It adds riveted plated walls (a navy lower band up to 1.0 m and a lighter plate above), a tread deck, a riveted ceiling, hull ribs every 2.5 m, pipe and cable runs along the ceiling edge, doorway thresholds, one slanted stencilled EXIT sign with an arrow, and caged bulkhead lamps. All of it is visual only.

**Change request (user-approved, after tasks 1 to 8 were done):** the seven signs became one. Only the EXIT sign at x 77 in Corridor C stays, tilted 35 degrees in the wall plane with its east end lower, like a sign knocked loose when the ship listed. The other six signs (three EXIT, two CREW, one DECK C), their two materials and the crew and deck textures are removed. The single sign texture is a 32 x 12 EXIT PNG (repacked in commit `7f824e9`: 1 px gaps, 2 px margins, full arrow).

**Why the corridors are dressed (for a beginner):** the player spends most of the 5 to 10 minutes of Day 1 walking down these corridors, and the chase ends at the end of the longest one. A grey box does not say "ship". Plates, pipes, a sign and lamps tell the player where they are without much text, and the exit arrow near the end quietly points the way to the door at x = 82, which helps the player during the chase.

**Why the mood must not change (for a beginner):** the project pillar is "atmosphere over action". The fear comes from dim light and fog. The user checked the new look in the game and likes the room lighting as it is. A texture that is brighter than the grey box would make the corridors feel safer, and a new light would do the same. The six textures were therefore brightness-matched to `gray_box_albedo.png` (linear mean about 0.33). The shader uses the same tints as the grey box (0.6 for walls, (0.5, 0.5, 0.55) for floor and ceiling). The lights, the ambient light and the PS1 depth fog stay exactly as they are. This spec states that as a testable requirement (Requirement 4).

**Numbers read from the repo (the starting point of this spec):**
- Corridors: `Seg_Corridor_A` x 0 to 15 (15 m), `Seg_Corridor_B` x 27 to 47 (20 m), `Seg_Corridor_C` x 57 to 82 (25 m). The three add up to 60 m. Doorways sit at x = 15, 27, 47, 57 and 82.
- Interior of a corridor: wall faces at z = -1.2 and z = +1.2 (2.4 m wide), floor top at y = 0, ceiling underside at y = 3.0 (3.0 m high). The doorway pillars span z 1.0 to 1.2, so the doorway openings are |z| < 1.0 (2.0 m wide).
- Corridor meshes: `Seg_Corridor_A` has 7, `Seg_Corridor_B` has 8 and `Seg_Corridor_C` has 9, which makes 24 `MeshInstance3D` nodes (floor, ceiling, long walls, and the closed end wall and doorway pillars). The rooms (`Room_Atrium`, `Room_Crew`, `ExitChamber`, `SideRoom_Cabin`, `SideRoom_Galley`, `SideRoom_Hold`) have 46 meshes. The level has 70 `CollisionShape3D` nodes under 9 `StaticBody3D` nodes.
- One mesh resource is shared between a corridor and a room: `BoxMesh_11` (10.4 m wall) is used by `Seg_Corridor_C/Wall_z00Mesh` and by `Room_Crew/Wall_z00Mesh`. Setting a material on that resource would change the Crew Room, which must stay grey. Requirement 2.6 covers this.
- The side-room opening of `SideRoom_Hold` leaves a gap in the z = -1.3 wall of Corridor C between x = 67.2 and x = 68.8, so a rib at x = 68.25 on that side would hang in the air.
- Found while reading the level for the design: `SideRoom_Hold/Wall_z10Mesh` (x 63.8 to 67.2) and `Wall_z11Mesh` (x 68.8 to 72.2) are 0.2 m thick and stand at z -1.2 to -1.0, directly in front of the Corridor C wall. In those two x ranges the visible face of the z = -1.2 side is a grey room mesh at z = -1.0, not the corridor wall. This spec leaves them as they are (the rooms stay grey and collision stays unchanged). They are called the Hold_Liner in this document.
- The camera: `Camera3D` in `player.tscn` has no `fov` override, so it uses the Godot default of 75 degrees (vertical). The internal render size is 320 x 240 (`PS1Viewport`). One metre at 8 m distance is therefore about 19.5 internal pixels.
- Lights: 11 `OmniLight3D` nodes (10 under `Lights` and `DoorLamp`). Corridor lights are at x = 7.5, 32, 42, 63 and 77, y = 2.5, z = 0, range 9, energy 0.9, attenuation 1.5. The ambient light is (0.32, 0.37, 0.45) at energy 0.2.
- Fog: `fog_near` 2.0 m and `fog_far` 15.0 m. A surface 8 m away is about 46 % fogged and a surface 15 m or more away is fully fogged, so the sign 15 m away cannot be seen.
- The player capsule has radius 0.4 and height 1.8, and the eye is at 1.6. A wall stops the capsule centre at |z| = 0.8. The stalker has no collision, and its chase target is clamped to |z| of at most 0.9 in corridors. The stalker is about 2.4 m tall (legs 1.1 + torso 0.9 + head 0.4, from `stalker.tscn`).
- The exit door at x = 82: jambs at door-local z of +/-1.15 (world x 81.3 to 81.8, z 1.0 to 1.3), lintel at y 2.75 to 3.0, slab 0.3 m thick (world x 81.85 to 82.15), lamp at (81.4, 2.6, 0).

**Design decisions taken by the user (final, not re-asked here):**
1. The corridors get the riveted plated look (navy lower band up to 1.0 m, lighter plate above, tread deck, riveted ceiling).
2. The rooms stay grey for now and keep `ShaderMaterial_wall` and `ShaderMaterial_floor`. The user prefers the room lighting as it is.
3. The mood does not change: the same dim blue-grey light and the same PS1 depth fog. No light energy, ambient energy or tint is raised to compensate, and no new light brightens the corridors.
4. A later, separate spec makes the ship dark until the lights are restored (around Day 3 or Day 5), with item quests brightening it step by step. That spec is not part of this one.

**Builds on (consumed unchanged):** `ps1-renderer-core`, `ps1-post-process`, `sunken-ship-day-1`, `stalker-enemy` and `audio-atmosphere`. This spec is game-side only. It edits `day1_level.tscn`, adds a few textures and tests, and updates `docs/kiro-usage.md`. It does not edit `player.gd`, `flashlight.gd`, `stalker.gd`, `audio_manager.gd` or anything under `game/addons/ps1_resurrect/`, and it adds no autoload.

**Done when:** all 24 corridor meshes share one ship material and all 46 room meshes keep their grey materials. The corridors show ribs, pipes, thresholds, one slanted EXIT sign with its arrow pointing east, and lamp fittings. The light, ambient and tint values equal the recorded ones. No dressing node has collision or crosses the route envelope. The draw-call and light budgets hold. The whole test suite (217 tests at the start of this spec) still passes together with the new smoke tests. The user's eye check confirms the look and the mood. The Seam_Fix (commit `aed17b8`) is approved and kept: the user compared the before-and-after screenshots. The web build stays NOT VERIFIED.

## Glossary

- **Level**: The scene `game/lost_souls/level/day1_level.tscn`, root node `ShipInterior`.
- **Corridor_Segments**: The three `StaticBody3D` nodes `Seg_Corridor_A` (x 0 to 15), `Seg_Corridor_B` (x 27 to 47) and `Seg_Corridor_C` (x 57 to 82).
- **Corridor_Meshes**: The 24 `MeshInstance3D` children of the Corridor_Segments (7 in A, 8 in B, 9 in C): floors, ceilings, long walls, the closed end wall of A and the doorway pillars.
- **Room_Bodies**: The six `StaticBody3D` nodes `Room_Atrium`, `Room_Crew`, `ExitChamber`, `SideRoom_Cabin`, `SideRoom_Galley` and `SideRoom_Hold`.
- **Room_Meshes**: The 46 `MeshInstance3D` children of the Room_Bodies.
- **Grey_Materials**: The two existing `ShaderMaterial` sub-resources `ShaderMaterial_wall` (albedo (0.6, 0.6, 0.6)) and `ShaderMaterial_floor` (albedo (0.5, 0.5, 0.55)) that use the addon shader `ps1_surface.gdshader`.
- **Grey_Box_Texture**: `game/lost_souls/level/gray_box_albedo.png`.
- **Ship_Shader**: `game/lost_souls/level/ps1_ship_surface.gdshader`, the game-side shader with world-space UVs, a two-tone wall, a deck and a ceiling.
- **Ship_Material**: The single `ShaderMaterial` sub-resource `ShaderMaterial_ship` in the Level that uses the Ship_Shader.
- **Ship_Textures**: The six 64 x 64 PNGs in `game/lost_souls/textures/`: `ship_wall_upper.png`, `ship_wall_lower_navy.png`, `ship_deck_tread.png`, `ship_ceiling.png`, `ship_pipe.png` and `ship_rust_trim.png`.
- **Sign_Texture**: The one new original PNG for the stencilled sign, 32 x 12 pixels: `ship_sign_exit.png` (`EXIT` and an east-pointing arrow, repacked in commit `7f824e9` with 1 px gaps, 2 px margins and a full arrow). It is generated with Python (Pillow and numpy) from glyphs drawn as pixel rows, in the same way as `hazard_stripe.png`.
- **Hold_Liner**: The two `SideRoom_Hold` wall meshes `Wall_z10Mesh` (x 63.8 to 67.2) and `Wall_z11Mesh` (x 68.8 to 72.2), whose faces stand at z = -1.0 inside Corridor C.
- **Long_Wall_Meshes**: The seven long wall `MeshInstance3D` nodes of the Corridor_Segments (`Wall_z00Mesh` and `Wall_z10Mesh` in A and B; `Wall_z00Mesh`, `Wall_z01Mesh` and `Wall_z10Mesh` in C). They use five `BoxMesh` resources after the split of Requirement 2.6.
- **Seam_Fix**: The change of Requirement 10: a higher `subdivide_width` on the five Long_Wall_Meshes `BoxMesh` resources.
- **Letter_Height_Pixels**: The number of internal pixels (240 px tall viewport, 75 degree vertical field of view) that a letter of a given height in metres covers at a given distance: `height_m * (120 / tan(37.5 degrees)) / distance_m`, where 120 / tan(37.5 degrees) is about 156.4.
- **LETTER_HEIGHT_M**: The single constant 0.44 (metres) from which the Sign quad size (0.44 * 32 / 7 by 0.44 * 12 / 7, about 2.01 x 0.75 m) and the readable-range table are derived. At 8 m it gives Letter_Height_Pixels of 0.44 * 156.4 / 8 = 8.60.
- **Mean_Linear_Albedo**: For a texture, the mean over all pixels of the average of the linear red, green and blue values (sRGB converted to linear).
- **Documented_Mean**: The linear mean written in `game/lost_souls/textures/CREDITS.md`: 0.33 for the Grey_Box_Texture and `ship_wall_upper.png`, 0.22 for `ship_wall_lower_navy.png`, 0.30 for `ship_deck_tread.png` and 0.26 for `ship_ceiling.png`. The CREDITS file gives no mean for `ship_pipe.png` and `ship_rust_trim.png`.
- **Interior**: The inside of a corridor: |z| at most 1.2, y from 0 to 3.0.
- **Route_Envelope**: The volume |z| < 0.95, 0.03 <= y <= 2.65, over the full x range of the three Corridor_Segments. It holds the player capsule (radius 0.4, so the centre stays within |z| 0.8), the stalker (about 2.4 m tall, chase target within |z| 0.9) and the doorway openings (|z| < 1.0).
- **Dressing_Root**: A single new `Node3D` named `ShipDressing`, a direct child of the Level root, that holds every new visual.
- **Dressing_Nodes**: Every node under the Dressing_Root. For a `MultiMeshInstance3D`, the placement rules of Requirement 6 apply to the world AABB of each instance (the Thresholds node holds floor strips and Header_Strips), and the Light_Count of Requirement 9.3 uses the world AABB of all instances together.
- **Rib**: A hull rib, a rust-textured visual strip on a corridor wall at a Rib_Position.
- **Rib_Pitch**: The distance between neighbouring Rib_Positions, 2.5 m.
- **Rib_Position**: The x value `segment_start + 1.25 + 2.5 * k` (k = 0, 1, ...) that lies inside a Corridor_Segment. That gives 6 positions in A (1.25 to 13.75), 8 in B (28.25 to 45.75) and 10 in C (58.25 to 80.75).
- **Pipe_Run**: A pipe or cable run along the ceiling edge, textured with `ship_pipe.png`.
- **Threshold**: A flat strip across a doorway floor, textured with `ship_rust_trim.png`.
- **Header_Strip**: A flat strip across a doorway ceiling, drawn with the same mesh and material as the Threshold (0.40 x 0.03 x 2.0 m), at y 2.97 to 3.00, that covers the coplanar ceiling overlap at the doorway.
- **Sign**: A flat stencilled-paint quad on a corridor wall that uses the Sign_Texture. The level has exactly one: `Sign_Exit_77`.
- **Exit_Arrow**: The Sign, whose texture shows an arrow, placed so that the arrow points toward +X (positive world x component), the direction of the exit door.
- **Sign_Tilt**: The rotation of the Sign about the world z axis (in the wall plane) by -35 degrees, `Basis(Vector3(0, 0, 1), deg_to_rad(-35.0))`, which lowers the east end of the Sign.
- **Tilted_AABB**: The world AABB of the tilted Sign quad. Its width is `2.0114 * cos(35 deg) + 0.7543 * sin(35 deg)`, about 2.080 m (x 75.960 to 78.040), and its y span is about 0.714 to 2.486 (a vertical span of about 1.77 m).
- **Bulkhead_Lamp**: A caged lamp fitting, a visual mesh on the ceiling that has no light of its own.
- **Existing_Lights**: The 11 `OmniLight3D` nodes of the Level at the start of this spec (commit `17d42ba`): `Omni_CorridorA`, `Omni_AtriumW`, `Omni_AtriumE`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit`, `Omni_ClueLamp` and `DoorLamp`.
- **Mood_Record**: The recorded values, in the smoke test, of the Existing_Lights (position, colour, energy, range, attenuation), of the `Environment_route` resource (background colour, ambient colour, ambient energy, ambient source) and of the Grey_Materials parameters, taken from the Level at commit `17d42ba`.
- **Door_Keep_Out**: The world AABBs of the `Slab` (in the closed pose at local y 1.5 and the open pose at local y 4.0), `HazardBand`, `Frame` nodes (`JambL`, `JambR`, `Lintel`) and the `DoorLamp` position, each expanded by 0.05 m, plus the whole x range 81.25 to 82.25 for the dressing.
- **Draw_Call**: One visible surface of one `MeshInstance3D`, or one `MultiMeshInstance3D`, counted as one.
- **Light_Count**: For a mesh, the number of `OmniLight3D` nodes whose `omni_range` is at least the distance from the light position to the closest point of the mesh's world AABB (the same definition as the stalker door smoke test).
- **Fog_Near** and **Fog_Far**: The PS1 fog distances, 2.0 m and 15.0 m (`ps1_fog_near` and `ps1_fog_far` in `project.godot`).
- **Seam**: The diagonal lighting seam on long wall boxes that comes from per-vertex lighting (the PS1 look). It also appears in the grey version.

## Requirements

### Requirement 1: Textures and their imports

**User Story:** As a developer, I want every dressing texture to load, stay within the PS1 texture limits and be imported, so that the corridors render in the editor, the tests and the web build.

#### Acceptance Criteria

1. THE Ship_Textures SHALL be six PNG files of 64 x 64 pixels in `game/lost_souls/textures/`, as committed on this branch.
2. THE Sign_Texture SHALL be one PNG file in `game/lost_souls/textures/`, 32 x 12 pixels and in any case at most 256 x 256 pixels.
3. WHEN `load()` is called with the path of any Ship_Texture or the Sign_Texture, THE Level SHALL receive a `Texture2D` whose width and height are each at most 256.
4. THE `.import` file of every Ship_Texture and the Sign_Texture SHALL set `mipmaps/generate=false` and `compress/mode=0`, so that each texture stays blocky and lossless.
5. THE Sign_Texture SHALL contain at most 3 distinct colours, with no gradients and no anti-aliased edges.
6. THE Sign_Texture SHALL be original project art generated with Python from hand-drawn pixel-row glyphs, in the same way as `hazard_stripe.png`, with no third-party font file and no third-party image.
7. WHEN a PNG is added, THE project SHALL commit the `.import` file that `godot --headless --import` creates, with the import run twice so that the files and `.uid` data settle.
8. THE file `game/lost_souls/textures/CREDITS.md` SHALL keep the six Ship_Texture rows and SHALL state that the Sign_Texture is original to the project and generated with Python (only the EXIT sign remains, so `CREDITS.md` has no crew or deck sign row).
9. THE project SHALL commit the Sign_Texture and its `.import` file, SHALL NOT keep `ship_sign_crew.png`, `ship_sign_deck.png` or their `.import` files, and SHALL NOT commit the Python generator script.

### Requirement 2: One ship material on the 24 corridor meshes

**User Story:** As a player, I want the corridor walls, floors and ceilings to look like a plated ship, so that the corridors read as part of a ship.

#### Acceptance Criteria

1. THE Level SHALL contain exactly one `ShaderMaterial` sub-resource named `ShaderMaterial_ship` that has the Ship_Shader as its shader.
2. THE Ship_Material SHALL set `upper_tex` to `ship_wall_upper.png`, `lower_tex` to `ship_wall_lower_navy.png`, `deck_tex` to `ship_deck_tread.png` and `ceil_tex` to `ship_ceiling.png`.
3. THE Ship_Material SHALL set `band_top` to 1.0 and `uv_scale` to 1.0 (one texture repeat per metre), and SHALL set `wall_tint` to (0.6, 0.6, 0.6, 1.0) and `floor_tint` to (0.5, 0.5, 0.55, 1.0), equal to the Grey_Materials tints.
4. THE effective material of each of the 24 Corridor_Meshes SHALL be the Ship_Material, where the effective material is the `material_override` if set and otherwise the material of surface 0.
5. THE effective material of each of the 46 Room_Meshes SHALL remain `ShaderMaterial_wall` or `ShaderMaterial_floor`, with unchanged parameters and the addon shader `ps1_surface.gdshader`.
6. IF a `BoxMesh` resource is used by both a Corridor_Mesh and a Room_Mesh, THEN THE Level SHALL give the Corridor_Mesh its own new `BoxMesh` resource (with the same size and subdivisions, and not a `material_override`), so that `Room_Crew/Wall_z00Mesh` keeps `BoxMesh_11`, its size and its grey material.
7. THE Level SHALL contain no `BoxMesh` resource that is used by both a Corridor_Mesh and a Room_Mesh.
8. THE Corridor_Meshes and Room_Meshes SHALL keep their node names, parent nodes, transforms and `BoxMesh` sizes, except for the subdivision change allowed by Requirement 10.
9. THE Ship_Shader SHALL load as a spatial shader from `res://lost_souls/level/ps1_ship_surface.gdshader`, and the Level SHALL load with zero shader or resource errors in the test output.

### Requirement 3: PS1 behaviour of the ship shader

**User Story:** As the addon author, I want the corridors to keep every PS1 quirk and to keep the shader math identical to the addon, so that the showcase game still proves the addon.

#### Acceptance Criteria

1. THE files under `game/addons/ps1_resurrect/` and the file `ps1_math.gd` SHALL have no change in this spec.
2. THE Ship_Shader SHALL introduce no new PS1 formula.
3. THE Ship_Shader SHALL contain the same vertex snap expression (`floor(clip.xy / clip.w * half_res + 0.5) / half_res * clip.w`), the same affine UV expression (the UV multiplied by `clip.w` in the vertex stage and divided by the stored w in the fragment stage) and the same depth-cue expression (`clamp((-view_pos.z - ps1_fog_near) / range, 0.0, 1.0)`) as `ps1_surface.gdshaderinc`.
4. THE Ship_Shader SHALL declare the same seven global uniforms as the addon include (`ps1_snap_enabled`, `ps1_snap_resolution`, `ps1_affine_enabled`, `ps1_fog_enabled`, `ps1_fog_color`, `ps1_fog_near` and `ps1_fog_far`), so that the snap, affine and fog toggles update the corridors live.
5. WHEN the user switches one of the six quirk keys, THE corridors SHALL change like every other surface, where snap, affine and fog act through the shared global uniforms and the post-process quirks act on the whole image.
6. THE Ship_Shader SHALL declare all four texture samplers with `filter_nearest` and no mipmaps, and SHALL use vertex lighting (`vertex_lighting` render mode).
7. THE Ship_Shader SHALL keep the `fog_disabled` render mode, so that the PS1 per-vertex depth cue is the only fog in the corridors.

### Requirement 4: The mood does not change

**User Story:** As the designer, I want the corridors to stay as dim and foggy as before, so that the fear still comes from the dark and the fog.

#### Acceptance Criteria

1. THE Level SHALL contain no `OmniLight3D`, `SpotLight3D` or `DirectionalLight3D` node other than the 11 Existing_Lights.
2. THE position, colour, energy, range, attenuation and shadow setting of each Existing_Light SHALL equal the Mood_Record.
3. THE `Environment_route` resource SHALL keep its background colour, ambient colour, ambient energy and ambient light source equal to the Mood_Record.
4. THE Ship_Material tints SHALL equal the Grey_Materials tints (0.6 and (0.5, 0.5, 0.55)), and the Grey_Materials parameters SHALL equal the Mood_Record.
5. THE Mean_Linear_Albedo of each Ship_Texture that has a Documented_Mean SHALL be within 0.1 of that Documented_Mean.
6. THE area-weighted Mean_Linear_Albedo of the Ship_Material surfaces SHALL be within 0.1 of the Grey_Box_Texture's measured Mean_Linear_Albedo, and SHALL be at most 0.02 above it, where, per metre of corridor length, the floor (2.4 m of `ship_deck_tread.png`), the ceiling (2.4 m of `ship_ceiling.png`) and the two walls (6.0 m in total, one third `ship_wall_lower_navy.png` for the lower band of 1.0 m and two thirds `ship_wall_upper.png` for the upper plate of 2.0 m) are weighted by those lengths.
7. THE Dressing_Nodes SHALL have no emission, so that the materials of ribs, pipes, thresholds, signs and lamps contribute no light and no glow.
8. THE albedo tint of every Dressing_Node material SHALL have each colour channel at most 0.6.
9. THE PS1 fog distances and global fog colour in `project.godot` SHALL keep their present values (Fog_Near 2.0 m and Fog_Far 15.0 m).

### Requirement 5: Ribs, pipe runs and thresholds

**User Story:** As a player, I want ribs, pipes and doorway thresholds in the corridors, so that the corridors feel like a hull and not like a box.

#### Acceptance Criteria

1. THE Level SHALL contain the Dressing_Root, and every new visual SHALL be a descendant of the Dressing_Root.
2. THE Ribs SHALL stand at the Rib_Positions on both long walls of each Corridor_Segment, textured with `ship_rust_trim.png`, each 0.20 m wide along x and protruding 0.08 m from the wall face.
3. WHERE the long wall mesh at a Rib_Position does not cover that x value, THE Level SHALL place no Rib there (the z = -1.3 wall of Corridor C has such a gap from x = 67.2 to x = 68.8, which removes the Rib at x = 68.25 on that side).
4. THE x distance between two neighbouring Ribs on the same wall SHALL be a multiple of the Rib_Pitch (2.5 m).
5. THE Pipe_Runs SHALL be textured with `ship_pipe.png`, SHALL run along the ceiling edge of both long walls of each Corridor_Segment with a diameter of 0.12 m, and SHALL cover at least half of the length of each Corridor_Segment on each wall.
6. THE Level SHALL contain one Threshold at each of the five doorways (x = 15, 27, 47, 57 and 82), each at most 0.03 m high.
7. THE Threshold at x = 82 SHALL lie west of the Door_Keep_Out and within 1.0 m of it.
8. WHEN a Threshold, Rib or Pipe_Run is added, THE Level SHALL create it without any `.gd` script on the node.
9. THE Rib_Positions on a wall SHALL keep the whole Rib width (x plus or minus 0.10 m) inside the x range of one long wall mesh of that wall, and SHALL keep it at least 0.40 m west of the Door_Keep_Out.
10. THE Pipe_Runs SHALL end at least 0.40 m west of the Door_Keep_Out and at least 0.20 m from each doorway pillar.
11. THE Threshold at each doorway SHALL span the doorway opening (2.0 m along z) and be 0.40 m long along x.
12. THE Level SHALL contain four Header_Strips at x = 15, 27, 47 and 57, each 0.40 m long along x, 2.0 m along z and 0.03 m tall, with y from 2.97 to 3.00, drawn by the same `MultiMeshInstance3D` and mesh as the Thresholds of that segment, so that the Thresholds node holds 9 instances in total (5 floor strips and 4 Header_Strips).

### Requirement 6: The route stays clear and the dressing has no collision

**User Story:** As a player, I want the dressing to be only visual, so that the run to the exit door is never blocked or snagged.

#### Acceptance Criteria

1. THE world AABB of each wall-mounted Dressing_Node SHALL lie at |z| of at least 0.95, so that the protrusion from a wall face at |z| = 1.2 is at most 0.25 m.
2. THE world AABB of each ceiling-mounted Dressing_Node SHALL lie at y of at least 2.65, so that the protrusion below the ceiling underside (y 3.0) is at most 0.35 m.
3. THE world AABB of each floor-mounted Dressing_Node SHALL lie at y of at most 0.03.
4. THE world AABB of each Dressing_Node SHALL not overlap the interior of the Route_Envelope.
5. THE doorway openings (|z| < 1.0) at x = 15, 27, 47, 57 and 82 SHALL stay clear from y 0.03 up to y 2.65, which is more than the 1.8 m capsule height.
6. THE world AABB of each Dressing_Node SHALL not intersect the Door_Keep_Out.
7. THE Dressing_Nodes SHALL include no `CollisionObject3D` and no `CollisionShape3D` node.
8. THE 70 `CollisionShape3D` nodes under the nine `StaticBody3D` nodes of the Level SHALL keep their parent, name, transform and shape type and size equal to a recorded expectation.
9. THE spawn markers, the `ExitDoor` and its children (`Slab`, `HazardBand`, `Frame`, `DoorLamp`, emitters), the `ExitZone`, the `AtriumTrigger`, the `ClueObject` and the audio emitters SHALL keep their transforms and properties.
10. IF the stalker is at the edge of its chase clamp (|z| of 0.9), THEN the stalker body, which is about 0.5 m wide, MAY cut through a Rib as a visual-only overlap, and this spec SHALL accept that overlap because `stalker.gd` is not edited.

### Requirement 7: Stencilled signs and exit arrows

**User Story:** As a player, I want stencilled signs and arrows in the corridors, so that I get a quiet hint of where the exit is while I run.

#### Acceptance Criteria

1. THE Level SHALL contain exactly one Sign, the Exit_Arrow `Sign_Exit_77` at x 77 in Corridor C, and no other Sign in any Corridor_Segment.
2. THE arrow of the Exit_Arrow SHALL point toward +X in world space, which means the world direction of the arrow in the texture, after the Sign_Tilt, has a positive x component.
3. THE Exit_Arrow SHALL have its centre at x between 74 and 80, west of the Door_Keep_Out.
4. THE Level SHALL contain no Sign that reads `CREW` or `DECK C`, and no node named `Sign_Exit_05`, `Sign_Exit_12`, `Sign_Exit_37`, `Sign_Crew_44`, `Sign_Crew_59` or `Sign_Deck_62`.
5. THE Sign SHALL be rotated about the world z axis by the Sign_Tilt of -35 degrees (`Basis(Vector3(0, 0, 1), deg_to_rad(-35.0))`, a tolerance of 0.5 degrees), so that the east end of the Sign is lower than the west end and the quad stays in the wall plane.
6. THE Sign SHALL carry no ship name.
7. THE Sign SHALL be a flat quad, one mesh, mounted on the z = -1.2 long wall, with the sign plane between 0.01 m and 0.05 m in front of the wall face, centred at a height between 1.4 m and 1.8 m, where the quad's own size is at most 2.1 m wide and at most 0.8 m tall.
8. THE letters of the Sign SHALL be LETTER_HEIGHT_M = 0.44 m tall, so that Letter_Height_Pixels is 8.60, and so at least 8, at a distance of 8 m.
9. THE Sign SHALL use only the Sign_Texture, rendered with nearest filtering and an albedo tint of at most 0.6 per channel, and the Mean_Linear_Albedo of the Sign_Texture SHALL be at most 0.2.
10. THE Sign_Texture SHALL read as stencilled paint, in yellow on a plate colour, with flat colours only.
11. THE Tilted_AABB of the Sign SHALL be at most 2.1 m wide, SHALL span y 0.7 to 2.5 (below the pipe runs at y 2.79 and above the floor), SHALL stand where a corridor wall mesh covers it, SHALL stay at least 0.10 m clear of every Rib (the ribs at x 75.75 and 78.25 leave a free gap of 2.30 m, so the 2.080 m Tilted_AABB leaves about 0.110 m on each side), and SHALL stand outside the side-room gap (x 67.2 to 68.8) and outside the Hold_Liner (x 63.8 to 72.2) on the z = -1.2 wall of Corridor C.
12. WHEN the Sign is at a distance of Fog_Far (15 m) or more from the viewer, THE fog SHALL hide the Sign completely, and this spec SHALL record that the Sign is about 46 % fogged at 8 m and about 77 % fogged at 12 m.
13. THE design SHALL record the readable range of the Sign, including the foreshortening of a Sign that is mounted on a wall parallel to the walking direction.
14. THE `QuadMesh` of the Sign SHALL have a size of 0.44 * 32 / 7 by 0.44 * 12 / 7 metres (about 2.01 x 0.75 m) and a `subdivide_width` of at least 8, so that the affine texture warp does not bend the letters at grazing angles.
### Requirement 8: Caged bulkhead lamps that do not brighten the mood

**User Story:** As a player, I want the existing corridor light to look like it comes from lamp fittings, so that the light has a visible source without making the corridors brighter.

#### Acceptance Criteria

1. THE Level SHALL contain one Bulkhead_Lamp for each of the five corridor Existing_Lights (`Omni_CorridorA`, `Omni_CorridorB1`, `Omni_CorridorB2`, `Omni_CorridorC1` and `Omni_CorridorC2`).
2. THE distance from each of those five lights to the world AABB of its Bulkhead_Lamp SHALL be at most 0.6 m.
3. THE Bulkhead_Lamp SHALL be a visual mesh with no `Light3D` child and no emission.
4. THE world AABB of each Bulkhead_Lamp SHALL lie at y of at least 2.65.
5. THE Level SHALL keep every Existing_Light at its current position and with its current values.

### Requirement 9: Draw-call and light budgets

**User Story:** As a developer, I want the dressing to stay cheap, so that the web build can keep about 60 fps on a mid-range laptop.

#### Acceptance Criteria

1. THE Dressing_Nodes SHALL add at most 8 Draw_Calls per Corridor_Segment and at most 24 Draw_Calls in total.
2. THE Ribs of one Corridor_Segment SHALL be drawn with at most one `MultiMeshInstance3D`.
3. THE Light_Count of each Dressing_Node mesh SHALL be at most 6, using the world AABB of the mesh (for a `MultiMeshInstance3D`, the world AABB of its instances).
4. THE Light_Count of every existing `MeshInstance3D` within 10 m of x = 82 SHALL stay at most 6, as in the stalker door test.
5. THE Level SHALL use no thread and no feature that needs a special server header.

### Requirement 10: Wall seam reduction (approved and kept by the user)

**User Story:** As the designer, I want to reduce the diagonal lighting seam on long walls, with the look still matching the approved preview, so that the walls look cleaner without changing the PS1 vertex-lighting mood.

#### Acceptance Criteria

1. THE Level SHALL set `subdivide_width` of each of the five Long_Wall_Meshes `BoxMesh` resources to `ceil(size.x * 2)`, which is 31 for the 15.4 m wall of A, 41 for the 20.4 m wall of B, 27 for the 13.4 m wall of C, 51 for the 25.4 m wall of C and 21 for the new 10.4 m wall of C.
2. THE `BoxMesh` sizes, the `subdivide_height` and `subdivide_depth` values, the room meshes and the collision shapes SHALL stay unchanged.
3. THE Seam_Fix SHALL be applied in its own task and its own commit, so that the five `subdivide_width` values stay separable in the history (commit `aed17b8`).
4. WHEN the Seam_Fix was applied, THE user compared screenshots from before and after the change, taken at the same eye height (1.6 m) and look direction, in Corridor C at x = 60 and in Corridor B at x = 30. The user did this comparison.
5. THE Seam_Fix commit `aed17b8` SHALL stay in the branch, because the user approved it after the screenshot comparison.
6. THE Seam_Fix SHALL NOT be part of the automated acceptance of any other requirement, and its screenshot comparison SHALL be a manual check.

### Requirement 11: Smoke tests and regression

**User Story:** As a developer, I want automated smoke tests for the dressing, so that a later change cannot silently break the corridors.

#### Acceptance Criteria

1. THE new smoke tests under `game/tests/` SHALL walk the three Corridor_Segments and assert that exactly 24 meshes use the Ship_Material, and that all 46 Room_Meshes do not use it.
2. THE new smoke tests SHALL load each Ship_Texture and Sign_Texture and assert Requirement 1.3 and the `.import` settings of Requirement 1.4.
3. THE new smoke tests SHALL assert the shader path and the Ship_Material parameters of Requirement 2.2 and 2.3.
4. THE new smoke tests SHALL assert the Mood_Record, the Light node count and the tint equality of Requirement 4.
5. THE new smoke tests SHALL compute the Mean_Linear_Albedo of the textures from the pixels (pure computation) and check Requirement 4.5 and 4.6.
6. THE new smoke tests SHALL assert Requirements 3.3, 3.4 and 3.6 by reading the shader text files from `res://`.
7. THE new smoke tests SHALL assert the no-collision, clearance and keep-out rules of Requirement 6.
8. THE new smoke tests SHALL assert the draw-call and Light_Count budgets of Requirement 9.
9. THE new smoke tests SHALL assert the Rib_Positions, the Threshold and Header_Strip counts and positions, the single Sign, the Sign mesh size and `subdivide_width`, the Sign_Tilt, the Exit_Arrow direction after the tilt and the lamp distance rules of Requirements 5, 7 and 8.
10. WHEN the whole test suite runs, THE existing stalker, door and scene tests SHALL pass, and the total SHALL be at least the 217 tests at the start of this spec.
11. THE new tests SHALL never call `reload_current_scene()`, SHALL reset `GameState` and `AudioManager` in `before_test` and `after_test`, SHALL not pass a freed node to a typed parameter, and SHALL use explicit local types.
12. THE new GDScript SHALL use static typing and functions under 40 lines.
13. THE new smoke suite SHALL extend `res://tests/stalker_smoke_base.gd` to reuse its helpers, even where a helper name refers to the stalker.
14. THE new tests SHALL run each property test with at least 500 iterations and the fixed fuzzer seed 42.
15. THE new smoke tests SHALL assert the 70 `CollisionShape3D` nodes of Requirement 6.8 by path, transform and shape size, and the one-sign set of Requirement 7.1 and 7.4, and SHALL assert that no `BoxMesh` resource is shared between a Corridor_Mesh and a Room_Mesh (Requirement 2.7).
16. THE new smoke tests SHALL assert that the five Long_Wall_Meshes `BoxMesh` resources have the `subdivide_width` values of Requirement 10.1 and that every Room_Mesh keeps its original `subdivide_width`.

### Requirement 12: Disclosure and boundaries

**User Story:** As the author of the Devpost write-up, I want an accurate record of who made what, so that the disclosure of Claude's and Kiro's work stays correct.

#### Acceptance Criteria

1. THE file `docs/kiro-usage.md` SHALL keep the existing line (commit `d38520c`) that says Claude supplied the six textures, `CREDITS.md` and `ps1_ship_surface.gdshader`.
2. WHEN the tasks of this spec finish, THE file `docs/kiro-usage.md` SHALL gain a short bullet for the Kiro-written dressing, the one slanted EXIT sign and the generated Sign_Texture.
3. WHEN a session ends, THE file `docs/progress.md` SHALL record the work done in that session.
4. THE spec work SHALL stay on the branch `feature/ship-dressing` and SHALL reach `main` only through a pull request.
5. THE files `player.gd`, `flashlight.gd`, `stalker.gd`, `audio_manager.gd` and everything under `game/addons/ps1_resurrect/` SHALL have no change in this spec.
6. THE project SHALL keep exactly two autoloads, `GameState` and `AudioManager`.
7. THE `.import` and `.uid` files of every new resource SHALL be committed.

## Out of Scope

- The "ship stays dark until the lights are restored" spec (around Day 3 or Day 5, with item quests that brighten the ship step by step). It is a later, separate spec.
- Any change to the rooms: `Room_Atrium`, `Room_Crew`, `ExitChamber` and the three side rooms keep the grey materials.
- Any new light, any change to light energy, ambient energy, tints or fog, and any emissive or glowing surface.
- Any collision change, any change to the chase route, the 2.0 m doorways, the 4.0 m door range or the clue range.
- New audio, any enemy change, and any edit to the exit door, the spawn markers or the emitters.
- Any change to the addon or to `ps1_math.gd`, and any new PS1 quirk.
- The web export itself, and the web frame rate and appearance (NOT VERIFIED).
- Blender models and `.glb` files, readable long text on signs, a ship name on any sign, animation, and decals on the floor.
- Signs that hang across the corridor or face along the walking direction (a later option if the wall-mounted Signs prove too hard to read from far away).
- Any edit to the Hold_Liner (the grey `SideRoom_Hold` wall meshes that stand inside Corridor C), and any dressing on the rooms or side rooms.
- Committing the Python generator script of the Sign_Textures, and any automated test of the seam screenshots (the Seam_Fix comparison is a manual user check, because headless gdUnit4 has no renderer).
- Combat, inventory, save slots, Days 2 to 7, the outside seabed map and more creatures (roadmap only).

## Requirements-to-Verification Map

| Requirements | What is checked | How it is verified |
| --- | --- | --- |
| 1.1 to 1.5, 1.7 | Texture sizes, loading, import settings, colour count, `.import` files present | Headless smoke test (load, read pixels, read `.import` text) |
| 1.6, 1.8, 1.9 | Sign texture origin, credits (EXIT only), crew and deck PNGs deleted, generator not committed | Review of `CREDITS.md` and `git status`; the colour count is also checked by the smoke test |
| 2.1 to 2.8 | One Ship_Material, parameters, 24 corridor meshes, 46 room meshes grey, shared mesh split, no shared BoxMesh, names and sizes | Headless smoke test over the scene tree |
| 2.9 | Shader loads and compiles | Smoke test (clean load) and a run with no shader errors; the browser is NOT VERIFIED |
| 3.1, 3.2 | Addon and `ps1_math.gd` unchanged, no new formula | Review of `git diff` for those paths |
| 3.3, 3.4, 3.6, 3.7 | Same expressions, same globals, nearest filtering, vertex lighting, `fog_disabled` | Smoke test that reads both shader files from `res://` and compares strings |
| 3.5 | Six quirk keys still work in the corridors | The user's eye check with the quirk keys; shared globals checked by 3.4 |
| 4.1 to 4.4, 4.9 | Light, environment, tint and fog values unchanged | Smoke test against the Mood_Record |
| 4.5, 4.6 | Texture brightness near the documented means and near the grey box | Pure computation over the PNG pixels in a smoke test |
| 4.7, 4.8 | No emission, tints at most 0.6 | Smoke test over Dressing_Node materials |
| 4 (look) | The mood feels the same | The user's eye check |
| 5.1 to 5.12 | Dressing root, rib positions, size and gaps, pipe coverage and ends, thresholds and header strips, no scripts | Smoke test; the pure rib-position rule is also a property test (500 iterations, seed 42) |
| 6.1 to 6.7 | Protrusion limits, route envelope, keep-out, no collision | Smoke test with world AABBs |
| 6.8, 6.9 | Collision set and earlier-spec nodes unchanged | Smoke test against a recorded expectation, plus the existing stalker and door tests |
| 6.10 | Stalker clipping through ribs at the clamp edge | Accepted limit; the user's eye check |
| 7.1 to 7.9, 7.11, 7.14 | One sign only, no other sign, the 35 degree tilt, arrow direction after the tilt, placement, mount offset, size, tilted AABB clear of the ribs, letter height, mesh size and subdivision, tint, mean brightness | Smoke test; the letter height rule is also a property test (500 iterations, seed 42) |
| 7.10, 7.12, 7.13 | Stencilled look, readability in the fog, readable range | Computed fog fraction (`PS1Math.fog_factor`) plus the user's eye check |
| 8.1 to 8.5 | Lamp count, distance to lights, no light node, no emission, lights unchanged | Smoke test |
| 8 (look) | The light reads as coming from the lamps | The user's eye check |
| 9.1 to 9.4 | Draw-call and light budgets (the Compatibility renderer lights a mesh with about 8 lights at most) | Smoke test with the Light_Count helper |
| 9.5 | Single-threaded export rule | Review; the web build is NOT VERIFIED |
| 10.1, 10.2, 11.16 | Seam subdivision values, sizes unchanged, rooms unchanged (Seam_Fix kept) | Mesh property check in the smoke test |
| 10.3 to 10.6 | Own task and commit, before-and-after screenshots, approved and kept | Review of the commit list; the user's manual screenshot comparison (not part of the automated acceptance) |
| 11 | Test rules and the full suite | The gdUnit4 run (217 tests plus new ones) |
| 12 | Disclosure, untouched files, autoloads, branch | Review of `docs/` and `git diff`; the pull request |
| Web build | 60 fps, web look, browser shader compile | NOT VERIFIED by this spec |

## Resolved decisions

"User" marks a decision the user made, "Design" marks one the design can overrule.

1. **Corridors dressed, rooms grey (User):** the corridors get the plated look and the rooms keep the Grey_Materials. See Requirement 2.
2. **Mood fixed (User):** same light, same fog, no brightening compensation, no new light. See Requirement 4.
3. **Later dark-ship spec (User):** out of scope here.
4. **Shader is game-side (User):** the addon and `ps1_math.gd` stay unchanged, because the Ship_Shader reuses the addon expressions. See Requirement 3.
5. **Textures are brightness-matched (User):** the tints equal the grey-box tints and the textures carry the match, so no tint is raised.
6. **The sign texture is original art (User):** generated with Python (Pillow and numpy, run in isolated mode), from hand-drawn pixel-row glyphs and no font file, two or three flat colours, nearest filtering, at most 256 x 256 as the hard limit. The design uses one 32 x 12 EXIT PNG (repacked in commit `7f824e9`). The generator is not committed (Requirement 1.9).
7. **Exit arrows point east (User):** toward the door at x = 82.
8. **Lamps are visual only (User):** no new light, no emission.
9. **Clearance numbers (Design):** the Route_Envelope is |z| < 0.95 and y 0.03 to 2.65. That gives wall dressing at most 0.25 m deep (capsule stops at |z| 0.8 and the stalker target at |z| 0.9), ceiling dressing at most 0.35 m deep (stalker about 2.4 m, capsule 1.8 m) and floor dressing at most 0.03 m high.
10. **Rib grid (Design):** the first Rib is 1.25 m from the segment start, so Ribs keep at least 1.25 m from the doorway pillars and at least 0.4 m from the door frame (last Rib at x = 80.75).
11. **Gap in the wall (Design):** no Rib or Sign where the wall mesh has a gap (x 67.2 to 68.8 on the z = -1.3 side of Corridor C). The Ribs at x 65.75 and 70.75 on that side stand behind the Hold_Liner and are not visible; they are kept (the user accepted skipping only the gap).
12. **Budgets (Design):** at most 8 Draw_Calls per segment and 24 in total, and at most 6 lights per mesh. A hand count of the current scene gives at most 5 for a mesh as long as a whole segment (Corridor C: `Omni_Crew`, `Omni_CorridorC1`, `Omni_CorridorC2`, `Omni_Exit` and `DoorLamp`), so a segment-wide `MultiMeshInstance3D` still fits.
13. **Brightness check (Design):** the area-weighted means are about 0.29 for walls (1.0 m of 0.22 and 2.0 m of 0.33), 0.30 for the deck and 0.26 for the ceiling, all slightly darker than the grey box (0.33). The check allows 0.1 below and 0.02 above.
14. **Seam (User and Design):** optional and gated, approved and kept by the user (commit `aed17b8`). The corridor walls already use about one subdivision per metre, so the seam is present in the grey version too. See decision 22.
15. **Existing tests (Design):** the stalker door tests read only the door's own meshes and the shared light-budget helper, so they stay valid when the corridor meshes change their material.
16. **Ribs on both walls (User):** every 2.5 m at x = segment start + 1.25 + 2.5k, skipping the gap at x 68.25 on the z = -1.3 wall of Corridor C. Rib shape: a flat post 0.20 m wide, 3.0 m tall and 0.08 m deep (the user's rib depth decision), one `MultiMeshInstance3D` per segment (Requirement 5.2, 5.9 and 9.2). This resolves the open decisions "Rib shape and depth" and "MultiMesh or not".
17. **Pipe runs and thresholds (User and Design):** one run of 0.12 m diameter on each ceiling edge (y 2.85, |z| 1.04, spanning |z| 0.98 to 1.10 so that the inner face is not in the plane of the Hold_Liner face), thresholds 0.40 m by 0.03 m by 2.0 m at the five doorways, and four ceiling Header_Strips of the same size at x 15, 27, 47 and 57 (Requirement 5.5, 5.6, 5.11 and 5.12). This resolves "Pipe and cable runs" and "Threshold shape".
18. **Draw-call budget (User):** at most 8 per segment and 24 in total (Requirement 9.1). This resolves "Draw-call budget number".
19. **One slanted sign (User, change request):** the first plan had seven signs (three more `EXIT`, two `CREW` and a `DECK C`). The user cut it to one: the stencilled `EXIT` sign with an east-pointing arrow at x 77 in Corridor C, a single quad of about 2.01 x 0.75 m (letters 0.44 m tall, `subdivide_width` 8) on the z = -1.2 wall, tilted 35 degrees in the wall plane with its east end lower, like a sign knocked loose when the ship listed (Requirement 7.5). The user first chose 7 degrees, then re-tilted to 35 degrees (a 30 degree tilt was rejected: only 0.090 m clearance, which breaks Requirement 7.11). The tilted AABB is 2.080 m wide (x 75.960 to 78.040, y 0.714 to 2.486), so it stays 0.110 m clear of the ribs at x 75.75 and 78.25. A texture arrow pointing right still has a positive world x component. Because the wall-mounted Sign is seen at a grazing angle from far away, the design records its readable range (Requirement 7.13).
20. **Lamps (User and Design):** a caged bulkhead lamp is one `MultiMeshInstance3D` per segment of scaled boxes (housing, bottom plate and four cage posts), dark, no emission, hung on the ceiling at y 2.65 to 3.0 right above each of the five corridor omni lights (Requirement 8). This resolves "Lamp mesh design".
21. **Sign generator and imports (User):** the generator script is not committed, only the PNG and its `.import` file (Requirement 1.9). This resolves "Sign generator". After the change request only `ship_sign_exit.png` remains.
22. **Seam fix (User):** applied as an optional gated change, `subdivide_width` of 2 per metre on the five Long_Wall_Meshes `BoxMesh` resources only, in its own task and commit, approved and kept by the user after the screenshot comparison (commit `aed17b8`, Requirement 10). This resolves "Seam subdivision value K".
23. **Test helpers (User):** the new suite extends `res://tests/stalker_smoke_base.gd` and reuses its helpers (Requirement 11.13). The base class carries stalker-specific names such as `_spawn_manual`, but its `_walk`-style helpers are not in it: they are defined in `test_stalker_door_smoke.gd`, so the new suite defines its own small `_walk`, `_world_aabb` and `_distance_to_aabb`. This resolves "Test helpers".
24. **Corridor mesh split (User):** `Seg_Corridor_C/Wall_z00Mesh` gets its own new `BoxMesh` resource, and the shared `BoxMesh_11` stays with `Room_Crew` (Requirement 2.6). This resolves "Corridor mesh split".
25. **Brightness (User):** the texture means (about 0.29 walls, 0.30 deck and 0.26 ceiling against 0.33 for the grey box) are intended, and the tolerance of 0.1 below and 0.02 above stays (Requirement 4.5 and 4.6).
26. **Python (User):** `C:\Users\lophiiformes\AppData\Local\Programs\Python\Python312\python.exe -I` (isolated mode, Pillow and numpy installed) generates the Sign_Textures.
27. **Hold_Liner (Design, found while reading the level):** the Hold_Liner stays as it is (rooms stay grey, collision stays unchanged), so Signs avoid x 63.8 to 72.2 on the z = -1.2 wall of Corridor C (Requirement 7.11).
28. **Review fixes (User and Design):** lamp geometry re-derived (mount box 0.26 x 0.10 x 0.26 at y 2.90 to 3.00, four posts 0.02 x 0.16 x 0.02 at y 2.74 to 2.90, plate 0.30 x 0.02 x 0.30 at y 2.72 to 2.74; lamp AABB y 2.72 to 3.00); pipes moved to |z| 1.04 in every segment (the Corridor C pipe is 23.45 m long); one constant `LETTER_HEIGHT_M = 0.44` for the Sign letters; sign `QuadMesh` `subdivide_width` 8; four ceiling Header_Strips in the Thresholds `MultiMesh`.
