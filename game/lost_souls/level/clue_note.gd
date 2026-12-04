class_name ClueNote
extends MeshInstance3D
## Gives the two clue sheets their NotePaper textures when the level loads.

@onready var _back: MeshInstance3D = $SheetBack


func _ready() -> void:
	_apply_texture(self, NotePaper.CLUE_SEED)
	_apply_texture(_back, NotePaper.CLUE_BACK_SEED)


static func make_texture(paper_seed: int) -> ImageTexture:
	var size: Vector2i = NotePaper.SHEET_SIZE
	return ImageTexture.create_from_image(NotePaper.build(size.x, size.y, paper_seed))


func _apply_texture(sheet: MeshInstance3D, paper_seed: int) -> void:
	var material: ShaderMaterial = sheet.mesh.surface_get_material(0) as ShaderMaterial
	material.set_shader_parameter("albedo_texture", make_texture(paper_seed))
