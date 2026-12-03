# One-off export tool (Task 16.1, Requirement 30). Records the deck shot of commit e55eefd so the
# swell work can prove it never changes it. Run with:
#   godot --headless --path game --script res://tests/export_deck_fixture.gd
# Writes deck_shot_e55eefd.json and sea_shader_e55eefd.txt to game/tests/fixtures. Not game code.
extends SceneTree

const SHOT_SCENE_PATH: String = "res://lost_souls/level/deck_shot.tscn"
const JSON_PATH: String = "res://tests/fixtures/deck_shot_e55eefd.json"
const SHADER_PATH: String = "res://tests/fixtures/sea_shader_e55eefd.txt"
const STEP_S: float = 0.25
const END_S: float = 6.0


func _initialize() -> void:
	await process_frame
	var ok: bool = _export()
	quit(0 if ok else 1)


func _export() -> bool:
	var scene: PackedScene = load(SHOT_SCENE_PATH) as PackedScene
	if scene == null:
		push_error("cannot load the deck shot")
		return false
	var viewport: SubViewport = SubViewport.new()
	root.add_child(viewport)
	var shot: DeckShot = scene.instantiate() as DeckShot
	viewport.add_child(shot)
	var samples: Array = []
	var steps: int = roundi(END_S / STEP_S)
	for k: int in range(steps + 1):
		var t: float = STEP_S * float(k)
		shot.set_time(t)
		samples.append(_snapshot(shot, t))
	var json_ok: bool = _write(JSON_PATH, JSON.stringify({"samples": samples}, "\t"))
	var shader_ok: bool = _write(SHADER_PATH, SinkingShot.SEA_SHADER_CODE)
	viewport.remove_child(shot)
	shot.free()
	viewport.free()
	return json_ok and shader_ok


func _snapshot(shot: DeckShot, t: float) -> Dictionary:
	var sea: MeshInstance3D = shot.get_node("Sea/Sea") as MeshInstance3D
	var material: ShaderMaterial = sea.mesh.material as ShaderMaterial
	var colour: Color = material.get_shader_parameter("albedo_color")
	var out: Dictionary = {
		"t": t,
		"camera": _flat(shot.camera().transform),
		"elapsed": float(material.get_shader_parameter("elapsed")),
		"wave_amp": float(material.get_shader_parameter("wave_amp")),
		"albedo": [colour.r, colour.g, colour.b, colour.a],
	}
	out["sheets"] = _group(shot, "Sheets")
	out["spray"] = _group(shot, "Spray")
	out["foam"] = _group(shot, "Foam")
	return out


func _group(shot: DeckShot, label: String) -> Array:
	var found: Array = []
	var parent: Node = shot.get_node(label)
	for child: Node in parent.get_children():
		found.append(_flat((child as Node3D).transform))
	return found


func _flat(xf: Transform3D) -> Array:
	var b: Basis = xf.basis
	var o: Vector3 = xf.origin
	return [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z]


func _write(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % path)
		return false
	file.store_string(text)
	file.close()
	return true
