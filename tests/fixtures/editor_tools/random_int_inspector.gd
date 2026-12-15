@tool
extends EditorInspectorPlugin


func _can_handle(object: Object) -> bool:
	return object is Node2D


func _parse_begin(object: Object) -> void:
	var button: Button = Button.new()
	button.text = "Snap to grid"
	button.pressed.connect(func() -> void: object.position = object.position.snapped(Vector2(16, 16)))
	add_custom_control(button)


func _parse_property(object: Object, type: Variant.Type, name: String, hint_type: PropertyHint, hint_string: String, usage_flags: int, wide: bool) -> bool:
	if type == TYPE_INT and name.ends_with("_seed"):
		add_property_editor(name, RandomIntEditor.new())
		return true
	return false


class RandomIntEditor extends EditorProperty:
	var property_control: Button = Button.new()
	var current_value: int = 0
	var updating: bool = false

	func _init() -> void:
		add_child(property_control)
		add_focusable(property_control)
		refresh_control_text()
		property_control.pressed.connect(_on_button_pressed)

	func _on_button_pressed() -> void:
		if updating:
			return
		current_value = randi() % 100
		refresh_control_text()
		emit_changed(get_edited_property(), current_value)

	func _update_property() -> void:
		var new_value: int = get_edited_object()[get_edited_property()]
		if new_value == current_value:
			return
		updating = true
		current_value = new_value
		refresh_control_text()
		updating = false

	func refresh_control_text() -> void:
		property_control.text = "Value: " + str(current_value)
