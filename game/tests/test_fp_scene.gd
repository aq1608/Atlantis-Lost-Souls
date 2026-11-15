# Feature: first-person-controller — FP scene integration smoke + structure checks (Task 9.1, 9.2).
extends GdUnitTestSuite

## res:// paths for the three scenes this spec adds and renders through the reused PS1Viewport.
const FP_SCENE_PATH := "res://lost_souls/level/fp_scene.tscn"
const PLAYER_PATH := "res://lost_souls/player/player.tscn"
const ROOM_PATH := "res://lost_souls/level/gray_box_room.tscn"


# Feature: first-person-controller, Req 8: FP scenes load headless with zero errors.
## Load each scene as a PackedScene and instantiate it headless, asserting the expected root types.
## gdUnit4 cannot read a shader compile return code; a clean load + instantiate with the expected
## roots, plus the runner reporting 0 orphans, is the practical smoke signal that the scenes and
## their scripts/materials parse and build without error.
func test_fp_scenes_load_headless() -> void:
	var fp_packed := load(FP_SCENE_PATH) as PackedScene
	var player_packed := load(PLAYER_PATH) as PackedScene
	var room_packed := load(ROOM_PATH) as PackedScene
	assert_object(fp_packed).is_not_null()
	assert_object(player_packed).is_not_null()
	assert_object(room_packed).is_not_null()

	var fp_scene: Node = auto_free(fp_packed.instantiate())
	assert_object(fp_scene).is_not_null()

	var player: Node = auto_free(player_packed.instantiate())
	assert_object(player).is_not_null()
	assert_bool(player is Player).is_true()  # Player is a CharacterBody3D (class_name Player)
	assert_bool(player is CharacterBody3D).is_true()

	var room: Node = auto_free(room_packed.instantiate())
	assert_object(room).is_not_null()
	assert_bool(room is StaticBody3D).is_true()  # GrayBoxRoom root is a StaticBody3D


# Feature: first-person-controller, Req 8.1/8.2: player mounts under content_root() with a
# current camera.
## fp_scene mounts the player and room at RUNTIME in _ready() (via content_root().add_child), so
## they are NOT saved in the .tscn tree. Adding the scene under the in-tree test suite runs its
## _ready and the runtime mount synchronously, after which content_root() holds both a Player and
## the room, and the player's Camera3D is current.
func test_player_mounts_under_content_root_with_current_camera() -> void:
	var fp_packed := load(FP_SCENE_PATH) as PackedScene
	var scene: Node = auto_free(fp_packed.instantiate())
	add_child(scene)  # triggers _ready + the runtime content_root().add_child mounts synchronously
	await get_tree().process_frame  # lets any deferred mount settle before asserting

	var vp := scene.get_node("PS1Viewport") as PS1Viewport
	assert_object(vp).is_not_null()
	var root := vp.content_root()  # public API, not the private SubViewportA path (Req 8.5)
	assert_object(root).is_not_null()

	var player := root.get_node_or_null("Player") as Player
	assert_object(player).is_not_null()
	assert_bool(player is Player).is_true()

	var cam := player.get_node("PitchPivot/Camera3D") as Camera3D
	assert_object(cam).is_not_null()
	assert_bool(cam.current).is_true()  # the camera SubViewport A renders (Req 8.2)

	assert_object(_find_static_body(root)).is_not_null()  # GrayBoxRoom under content_root()


## Finds the first direct StaticBody3D child of root (the mounted GrayBoxRoom). Returns null if
## none.
func _find_static_body(root: Node) -> StaticBody3D:
	for child in root.get_children():
		if child is StaticBody3D:
			return child as StaticBody3D
	return null
