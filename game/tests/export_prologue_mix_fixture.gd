extends SceneTree
## Writes game/tests/fixtures/prologue_mix_levels.json from PrologueSound.
## Run: godot --headless --path game --script res://tests/export_prologue_mix_fixture.gd


func _init() -> void:
	var path: String = PrologueMixSamples.FIXTURE_PATH
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path).get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % path)
		quit(1)
		return
	file.store_string(JSON.stringify(PrologueMixSamples.build()))
	file.close()
	print("wrote ", path)
	quit()
