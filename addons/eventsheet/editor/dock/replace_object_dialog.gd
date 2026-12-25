# Godot EventSheets - the Replace Object References window: which reference goes (From), what takes
# its place (To), and Replace.
#
# Only the window lives here; the dock owns the edit itself. Replace stays off until To holds a
# reference that is written properly and is not the one in From, and the one thing that can be wrong
# with what was typed is said on a line under the field.
@tool
extends RefCounted

## The width the two rows are laid out at, at 1x.
const FIELD_WIDTH := 400.0
## What a reference may look like: self, a $Path or %Unique (quoted when a name needs it), a variable
## or a chain of them, or a get_node() call.
const REFERENCE_PATTERN := "^(self|[$%]\"[^\"]+\"|[$%][A-Za-z_]\\w*(/%?[A-Za-z_]\\w*)*|[A-Za-z_]\\w*(\\.[A-Za-z_]\\w*)*|get_node(_or_null)?\\(.+\\))$"


## Builds the window over `references` (what the selected rows name) with `suggestions` on the pick
## button beside To. `host` is the node that runs the sheet, from which references are counted to give
## From its class icons.
## Returns {dialog, from, to, pick, problem}.
static func build(references: PackedStringArray, suggestions: PackedStringArray,
		host: Node = null) -> Dictionary:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = EventSheetL10n.translate("Replace Object References")
	dialog.ok_button_text = EventSheetL10n.translate("Replace")
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = EventSheetPalette.scaled_f(FIELD_WIDTH)
	dialog.add_child(box)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	var from_options: OptionButton = OptionButton.new()
	for reference: String in references:
		var icon: Texture2D = _editor_icon(_class_named(reference, host))
		if icon != null:
			from_options.add_icon_item(icon, reference)
		else:
			from_options.add_item(reference)
	from_options.tooltip_text = EventSheetL10n.translate("Only whole references change: $Enemy never touches $EnemySpawner.")
	_row(grid, EventSheetL10n.translate("From:"), from_options)
	var to_edit: LineEdit = LineEdit.new()
	to_edit.tooltip_text = EventSheetL10n.translate("A node as $Path or %UniqueName, or self.")
	var line: HBoxContainer = HBoxContainer.new()
	line.add_child(to_edit)
	to_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Every node, whatever the box says: the button is for when the reader does not know the name.
	var pick: MenuButton = MenuButton.new()
	pick.flat = false
	pick.focus_mode = Control.FOCUS_ALL
	pick.text = "▾"
	var node_icon: Texture2D = _editor_icon("Node")
	if node_icon != null:
		pick.icon = node_icon
		pick.text = ""
	pick.tooltip_text = EventSheetL10n.translate("Choose a node.")
	line.add_child(pick)
	_row(grid, EventSheetL10n.translate("To:"), line)
	# The one thing wrong with what was typed, under the box it is about.
	var under: Control = Control.new()
	under.visible = false
	grid.add_child(under)
	var problem: EventSheetPopupUI.StateNote = EventSheetPopupUI.StateNote.new(EventSheetPalette.scaled_f(300.0))
	problem.plain = true
	grid.add_child(problem)
	problem.visibility_changed.connect(func() -> void: under.visible = problem.visible)
	dialog.register_text_enter(to_edit)
	# Enter on a refused value leaves the box ready to type in.
	to_edit.keep_editing_on_text_submit = true
	var menu: PopupMenu = pick.get_popup()
	var offered: PackedStringArray = PackedStringArray()
	menu.about_to_popup.connect(func() -> void:
		var from_ref: String = from_options.get_item_text(from_options.selected) if from_options.selected >= 0 else ""
		menu.clear()
		offered.clear()
		for reference: String in choices(suggestions, host, from_ref):
			var icon: Texture2D = _editor_icon(_class_named(reference, host))
			if icon != null:
				menu.add_icon_item(icon, reference)
			else:
				menu.add_item(reference)
			offered.append(reference))
	var check: Callable = func(_changed: Variant = null) -> void:
		var from_ref: String = from_options.get_item_text(from_options.selected) if from_options.selected >= 0 else ""
		var to_ref: String = to_edit.text.strip_edges()
		var said: String = problem_of(from_ref, to_ref)
		if said.is_empty() and to_ref != from_ref:
			said = missing_from_scene(to_ref, host)
		problem.say(said)
		# The window grew for the line under the field, so it closes up again when the line goes.
		if said.is_empty() and dialog.visible:
			dialog.reset_size.call_deferred()
		dialog.get_ok_button().disabled = to_ref.is_empty() or not said.is_empty() or to_ref == from_ref
	to_edit.text_changed.connect(check)
	from_options.item_selected.connect(check)
	# A pick from the list writes the field without a text_changed, so the field is read again as
	# the list closes.
	pick.get_popup().popup_hide.connect(check)
	menu.index_pressed.connect(func(index: int) -> void:
		to_edit.text = menu.get_item_text(index)
		check.call())
	check.call()
	return {"dialog": dialog, "from": from_options, "to": to_edit, "pick": pick, "problem": problem}


## What is wrong with `to_ref` as a replacement for `from_ref`, or "" when nothing is (an empty box
## and the same reference twice only keep Replace off; neither needs a sentence).
static func problem_of(from_ref: String, to_ref: String) -> String:
	if to_ref.is_empty() or to_ref == from_ref:
		return ""
	if RegEx.create_from_string(REFERENCE_PATTERN).search(to_ref) == null:
		return EventSheetL10n.translate("That is not a node reference.")
	return ""


## Every node the sheet can reach, as it would be written, then whatever else the sheet names,
## without the one being replaced.
static func choices(suggestions: PackedStringArray, host: Node, from_ref: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if host != null:
		var root: Node = host.owner if host.owner != null else host
		var nodes: Array[Node] = [root]
		nodes.append_array(root.find_children("*", "", true, false))
		for node: Node in nodes:
			if node == host or (node != root and node.owner != root):
				continue
			var reference: String = EventSheetNodeReference.reference_from_host(root, host, node)
			if reference.is_empty():
				reference = EventSheetNodeReference.dollar(str(host.get_path_to(node)))
			if reference != from_ref and not found.has(reference):
				found.append(reference)
	for suggestion: String in suggestions:
		# A node already listed is not offered again under another spelling; the sheet's own is self.
		var path: String = EventSheetNodeReference.path_of(suggestion)
		var named: Node = host.get_node_or_null(NodePath(path)) if host != null and not path.is_empty() else null
		if suggestion != from_ref and not found.has(suggestion) and (named == null or named == host):
			found.append(suggestion)
	return found


## "No node called X in this scene." for a $Path or %Name the open scene does not hold, or "". With
## no scene open nothing is said: there is nothing to look in.
static func missing_from_scene(reference: String, host: Node) -> String:
	if host == null or not (reference.begins_with("$") or reference.begins_with("%")):
		return ""
	var path: String = EventSheetNodeReference.path_of(reference)
	if path.is_empty() or host.get_node_or_null(NodePath(path)) != null:
		return ""
	return EventSheetL10n.translate("No node called %s in this scene.") % path.trim_prefix("%")


## The class of the scene node a reference names, or "Node" when the scene does not hold it.
static func _class_named(reference: String, host: Node) -> String:
	var path: String = EventSheetNodeReference.path_of(reference)
	var node: Node = host.get_node_or_null(NodePath(path)) if host != null and not path.is_empty() else null
	return node.get_class() if node != null else "Node"


static func _row(grid: GridContainer, words: String, field: Control) -> void:
	var label: Label = Label.new()
	label.text = words
	grid.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(field)


static func _editor_icon(icon_name: String) -> Texture2D:
	var theme: Theme = EventSheetPopupUI.editor_theme()
	if theme == null or not theme.has_icon(icon_name, "EditorIcons"):
		return null
	return theme.get_icon(icon_name, "EditorIcons")
