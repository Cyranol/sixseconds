extends Sprite2D

# 静态图只在入场和窗口变化时渲染一次，纹理保留在显存中。
var buffer := SubViewport.new()
var artwork := Node2D.new()

func _ready() -> void:
	centered = false
	buffer.disable_3d = true
	buffer.gui_disable_input = true
	buffer.size_2d_override_stretch = true
	add_child(buffer)
	buffer.add_child(artwork)
	texture = buffer.get_texture()
	get_viewport().size_changed.connect(fit)
	fit()

func fit() -> void:
	var logical := get_viewport_rect().size
	var margin := get_viewport().global_canvas_transform.origin
	buffer.global_canvas_transform = Transform2D(0, margin)
	buffer.size_2d_override = Vector2i(logical.round())
	buffer.size = get_window().size
	position = -margin
	scale = logical / Vector2(buffer.size)
	buffer.render_target_update_mode = SubViewport.UPDATE_ONCE
