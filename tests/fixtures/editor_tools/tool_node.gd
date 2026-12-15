@tool
extends Node2D

@export var radius: float = 64.0:
	set(value):
		radius = value
		queue_redraw()
@export_tool_button("Scatter", "RandomNumberGenerator") var scatter_action: Callable = scatter


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		rotation += delta


func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color.ORANGE, 2.0)


func scatter() -> void:
	for child: Node2D in get_children():
		child.position = Vector2.from_angle(randf() * TAU) * randf_range(0.0, radius)
	notify_property_list_changed()


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray = []
	if get_child_count() == 0:
		warnings.append("Add some children to scatter.")
	return warnings


func _validate_property(property: Dictionary) -> void:
	if property.name == "radius":
		property.usage |= PROPERTY_USAGE_READ_ONLY
