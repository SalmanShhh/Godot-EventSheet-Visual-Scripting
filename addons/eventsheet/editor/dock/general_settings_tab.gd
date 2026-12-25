# Godot EventSheets - the plugin's settings window (Tools > Settings): the few choices about how the
# editor behaves, and under them the rows extensions add with EventSheets.register_preference.
#
# Built fresh each time the window opens, so every control reads the stored choice as it is now and an
# extension registered a moment ago shows its row.
@tool
extends RefCounted

const LOOKUP_MODES: Array[String] = ["", "path", "guarded"]
const CODE_PANEL_SETTING := "eventsheets/editor/open_code_panel_by_default"
const EVENTSHEETS_API_PATH := "res://addons/eventsheet/api/eventsheets.gd"


## Opens the window over `dock`, which keeps it as a child and builds it on first use.
static func open(dock: Node) -> AcceptDialog:
	var window: AcceptDialog = dock.get_node_or_null("EventSheetSettings") as AcceptDialog
	if window == null:
		window = AcceptDialog.new()
		window.name = "EventSheetSettings"
		window.title = EventSheetL10n.translate("EventSheets Settings")
		window.ok_button_text = EventSheetL10n.translate("Close")
		EventSheetPopupUI.main_button(window.get_ok_button())
		window.add_child(EventSheetPopupUI.margined(VBoxContainer.new()))
		dock.add_child(window)
	var held: Node = window.find_children("*", "VBoxContainer", true, false)[0]
	for child: Node in held.get_children():
		held.remove_child(child)
		child.queue_free()
	held.add_child(build(dock))
	EventSheetPopupUI.popup_fitted(window, Vector2i(420, 0))
	return window


## The window's rows. `dock` owns Simple Mode, which View > Simple Mode flips too; null leaves that row out.
static func build(dock: Object) -> VBoxContainer:
	var page: VBoxContainer = EventSheetPopupUI.form_box()
	if dock != null and dock.has_method("set_simple_mode"):
		var simple: CheckBox = CheckBox.new()
		simple.name = "SimpleMode"
		simple.text = EventSheetL10n.translate("Simple mode")
		simple.tooltip_text = EventSheetL10n.translate("Shows fewer menus and hides the advanced verbs.")
		simple.button_pressed = bool(dock.call("is_simple_mode"))
		simple.toggled.connect(func(on: bool) -> void: dock.call("set_simple_mode", on))
		page.add_child(simple)
	var code_panel: CheckBox = CheckBox.new()
	code_panel.name = "CodePanel"
	code_panel.text = EventSheetL10n.translate("Show the code beside each sheet")
	code_panel.button_pressed = bool(ProjectSettings.get_setting(CODE_PANEL_SETTING, false))
	code_panel.toggled.connect(func(on: bool) -> void:
		ProjectSettings.set_setting(CODE_PANEL_SETTING, true if on else null)
		if Engine.is_editor_hint():
			ProjectSettings.save())
	page.add_child(code_panel)
	var lookups: OptionButton = OptionButton.new()
	lookups.name = "BehaviourLookups"
	for words: String in ["Automatic", "$Name", "get_node_or_null"]:
		lookups.add_item(EventSheetL10n.translate(words) if words == "Automatic" else words)
	lookups.select(maxi(LOOKUP_MODES.find(EventSheetEditorSettings.behaviour_lookups()), 0))
	lookups.tooltip_text = EventSheetL10n.translate("How an expression reaches a behaviour. get_node_or_null is safe when the node may be gone; Automatic uses it on sheets that spawn a lot.")
	lookups.item_selected.connect(func(index: int) -> void:
		EventSheetEditorSettings.set_behaviour_lookups(LOOKUP_MODES[index]))
	page.add_child(EventSheetPopupUI.form_row(EventSheetL10n.translate("Behaviour lookups:"), lookups, 150.0))
	# Extensions add their own settings here (EventSheets.register_preference).
	for builder: Callable in load(EVENTSHEETS_API_PATH).preference_builders():
		if builder.is_valid():
			var row: Variant = builder.call()
			if row is Control:
				page.add_child(row as Control)
	return page
