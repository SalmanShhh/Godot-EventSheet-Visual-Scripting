@tool
extends EditorResourcePreviewGenerator


func _handles(type: String) -> bool:
	return type == "Gradient"


func _generate(resource: Resource, size: Vector2i, metadata: Dictionary) -> Texture2D:
	var gradient: Gradient = resource as Gradient
	if gradient == null:
		return null
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for x: int in size.x:
		for y: int in size.y:
			image.set_pixel(x, y, gradient.sample(float(x) / size.x))
	return ImageTexture.create_from_image(image)


func _can_generate_small_preview() -> bool:
	return true
