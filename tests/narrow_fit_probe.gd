# Godot EventSheets - the event sheet's dock laid out at different heights by Godot itself, which needs a running tree.
#
# narrow_fit_test starts this file in a process of its own: outside the tree a control keeps the height it first asked for,
# so what is wrong only after a change of height cannot be seen there. Each step is read once the layout has come to rest.
extends SceneTree

const RESULT_PREFIX: String = "narrow_fit_probe"
const SENTENCE: String = "Invalid call. Nonexistent function 'hit' in base 'Nil', called from the event that answers when the player lands on the moving platform after the second jump."

var _checks: int = 0
var _fails: int = 0
var _editor: EventSheetEditor = null


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	EventSheetActiveTheme.publish(null)
	_editor = EventSheetEditor.new()
	_editor.setup(EventSheetResource.new())
	root.add_child(_editor)
	_editor.set_anchors_preset(Control.PRESET_TOP_LEFT)
	await _the_error_sentence()
	await _the_field()
	_editor.free()
	print("%s checks=%d fails=%d" % [RESULT_PREFIX, _checks, _fails])
	quit()


## The sentence takes the height of the lines it shows, whichever way the height went, so the buttons under it are inside.
func _the_error_sentence() -> void:
	await _dock_at(Vector2(380.0, 900.0))
	_editor.report_runtime_error(SENTENCE, "res://player.gd", 12)
	await _dock_at(Vector2(380.0, 900.0))
	var three: float = _asked()
	_check("with room the sentence has three lines", _lines_high(), 3)
	_editor._show_find_bar()
	for size: Vector2 in [Vector2(380.0, 360.0), Vector2(336.0, 330.0)]:
		_editor._find_bar.visible = size.y == 360.0
		await _dock_at(size)
		_check("%s: a low dock leaves it one line" % size, [_editor._runtime_error_label.max_lines_visible, _lines_high()], [1, 1])
		_check("%s: and every button of the bar is inside" % size, _outside(), [])
	_editor._find_bar.visible = false
	await _dock_at(Vector2(380.0, 900.0))
	_check("with room again it has all three back", [_asked(), _editor._runtime_error_label.size.y], [three, three])
	# The other way round: the error arrives while the dock is low.
	_editor.clear_runtime_error()
	await _dock_at(Vector2(380.0, 280.0))
	_editor.report_runtime_error(SENTENCE, "res://player.gd", 12)
	await _dock_at(Vector2(380.0, 280.0))
	_check("an error that comes in a low dock has one line", _lines_high(), 1)
	await _dock_at(Vector2(380.0, 900.0))
	_check("and three once there is room", _lines_high(), 3)
	_editor.clear_runtime_error()


## A toolbar at rest shows the same controls after the dock was low, so nothing but the field itself asks for a new layout.
func _the_field() -> void:
	for full: bool in [false, true]:
		_editor._menu_bar._full_toolbar = full
		_editor._menu_bar._apply_toolbar_expansion()
		for width: float in [336.0, 350.0, 300.0]:
			await _dock_at(Vector2(width, 700.0))
			var before: Rect2 = _editor._quick_add_edit.get_rect()
			for low: float in [230.0, 160.0]:
				await _dock_at(Vector2(width, low))
				_check("%d by %d, every button %s: nothing on the toolbar covers another" % [width, low, full], _covered(), [])
				await _dock_at(Vector2(width, 700.0))
				_check("%d after %d, every button %s: nor back with room" % [width, low, full], _covered(), [])
				_check("%d after %d, every button %s: the field is as it was" % [width, low, full], _editor._quick_add_edit.get_rect(), before)


func _dock_at(size: Vector2) -> void:
	_editor.size = size
	for frame: int in 6:
		await process_frame


func _asked() -> float:
	return _editor._runtime_error_label.get_combined_minimum_size().y


## How many lines of words the sentence asks the height of.
func _lines_high() -> int:
	var label: Label = _editor._runtime_error_label
	return roundi(_asked() / label.get_theme_font("font").get_height(label.get_theme_font_size("font_size")))


## The shown parts of the error bar that are not wholly inside the dock.
func _outside() -> Array:
	return _editor._runtime_error_strip.get_children().filter(func(part: Control) -> bool:
		return part.visible and not _editor.get_global_rect().encloses(part.get_global_rect())).map(func(part: Control) -> String: return part.get_class())


## The pairs of toolbar controls that lie over each other.
func _covered() -> Array:
	var shown: Array = _editor._toolbar.get_children().filter(func(part: Node) -> bool: return part is Control and (part as Control).visible)
	var pairs: Array = []
	for index: int in shown.size():
		for other: int in range(index + 1, shown.size()):
			if (shown[index] as Control).get_rect().intersects((shown[other] as Control).get_rect()):
				pairs.append("%s over %s" % [shown[index].name, shown[other].name])
	return pairs


func _check(label: String, actual: Variant, expected: Variant) -> void:
	_checks += 1
	if actual != expected:
		_fails += 1
		print("%s_fail %s: expected %s, got %s" % [RESULT_PREFIX, label, expected, actual])
