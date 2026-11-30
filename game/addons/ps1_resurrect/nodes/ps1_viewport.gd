class_name PS1Viewport
extends Control
## Full-screen PS1 post-process present pipeline.
##
## Two SubViewports: A renders the 3D scene at the internal resolution (mount game
## content under content_root()); B holds PostRect, a ColorRect running
## ps1_post.gdshader that samples A's texture and applies dither-then-quantize at
## internal resolution. Present (a nearest-filtered TextureRect) shows B's posted
## image, aspect-preserved and letterboxed to the window.
##
## When post_enabled is false the pipeline bypasses the post pass: A renders at the
## window size, Present shows A full-window with no letterbox, and B stops updating.

## Internal render resolution (the SubViewport size). Each component clamped to
## [1, 4096]. Changing it resizes both SubViewports on the next frame.
@export var internal_resolution: Vector2i = Vector2i(320, 240):
	set(value):
		internal_resolution = Vector2i(clampi(value.x, 1, 4096), clampi(value.y, 1, 4096))
		_apply_resolution()

## Present the posted image (true) or bypass the post pass (false). Read from this
## node property, never the editor-only ps1_post_enabled global uniform getter.
@export var post_enabled: bool = true:
	set(value):
		post_enabled = value
		_apply_mode()

## Constant fill shown behind the aspect-preserved image (the letterbox bars).
@export var letterbox_color: Color = Color(0, 0, 0, 1):
	set(value):
		letterbox_color = value
		if is_node_ready():
			_letterbox.color = letterbox_color

@onready var _sub_a: SubViewport = $SubViewportA
@onready var _sub_b: SubViewport = $SubViewportB
@onready var _post_rect: ColorRect = $SubViewportB/PostRect
@onready var _letterbox: ColorRect = $Letterbox
@onready var _present: TextureRect = $Letterbox/Present


## Returns SubViewport A, the node under which a game parents its 3D content.
func content_root() -> Node:
	return _sub_a


func _ready() -> void:
	# Bind source_tex in code (never serialized in the .tscn): PostRect samples A's
	# ViewportTexture. PostRect lives in B and samples A, so it never reads its own viewport.
	# Each instance gets its own material copy: the .tscn sub-resource is shared by
	# every instance, so binding on it would give all viewports the last source_tex.
	var mat := _post_rect.material as ShaderMaterial
	if mat != null:
		var own := mat.duplicate() as ShaderMaterial
		_post_rect.material = own
		own.set_shader_parameter("source_tex", _sub_a.get_texture())
	else:
		push_warning("PS1Viewport: PostRect has no ShaderMaterial; post pass inactive.")
	_letterbox.color = letterbox_color
	get_viewport().size_changed.connect(_update_present)
	_apply_resolution()
	_apply_mode()


## Resizes both SubViewports to the internal resolution, sizes PostRect to match
## (so the post pass runs one fragment per internal pixel), then re-lays the present.
func _apply_resolution() -> void:
	if not is_node_ready():
		return
	_sub_b.size = internal_resolution
	_post_rect.size = internal_resolution
	_update_present()


## Switches between posting (present B) and bypass (present A full-window). See the
## class doc for the bypass contract.
func _apply_mode() -> void:
	if not is_node_ready():
		return
	if post_enabled:
		_sub_b.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_sub_b.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_update_present()


## Nearest-upscale + aspect-preserve + letterbox. When posting, A stays at the
## internal resolution and Present shows B scaled by the fit factor, centered.
## When bypassing, A renders at the window size and Present shows A full-window.
func _update_present() -> void:
	if not is_node_ready():
		return
	var win := Vector2(get_viewport_rect().size)
	if post_enabled:
		_sub_a.size = internal_resolution
		_present.texture = _sub_b.get_texture()
		var internal := Vector2(internal_resolution)
		var fit := minf(win.x / internal.x, win.y / internal.y)
		# Snap the upscaled rect to whole pixels so the image never lands on a
		# half-pixel (which smears the nearest-filtered seam into an uneven row).
		var shown := (internal * fit).round()
		_present.size = shown
		_present.position = ((win - shown) * 0.5).round()
	else:
		_sub_a.size = Vector2i(maxi(int(win.x), 1), maxi(int(win.y), 1))
		_present.texture = _sub_a.get_texture()
		_present.size = win
		_present.position = Vector2.ZERO
