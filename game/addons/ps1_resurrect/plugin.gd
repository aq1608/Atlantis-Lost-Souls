@tool
extends EditorPlugin
## PS1 Resurrect editor plugin. Enabling it registers the shader globals the PS1 shaders need.


func _enable_plugin() -> void:
	var added: int = PS1Globals.register_missing()
	if added > 0:
		ProjectSettings.save()
		print("PS1 Resurrect: registered %d shader globals." % added)


func _disable_plugin() -> void:
	# The globals stay: user materials may still read them. See the README.
	pass
