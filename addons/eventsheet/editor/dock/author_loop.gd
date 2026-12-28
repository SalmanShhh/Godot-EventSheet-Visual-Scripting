# Godot EventSheets - the addon-author loop (dock subsystem)
#
# Extracted from EventSheetDock (decomposition arc, step 2): the Publish Preview
# window, the generated pack README, and the Test Bench. Surface collection and the
# README are pure statics over a sheet (the dock's delegates forward to them); the
# window/bench methods hold a dock back-reference for status, ownership and the
# current sheet.
@tool
class_name EventSheetAuthorLoop
extends RefCounted

var _dock: Control = null


func _init(dock: Control) -> void:
	_dock = dock


## Everything this sheet will publish to OTHER sheets' pickers, straight from the model
## (no compile round-trip): exposed functions, annotated block ACEs, signals-as-triggers
## and exported properties. Shared by the Publish Preview window and the pack README.
static func collect_publish_surface(sheet: EventSheetResource) -> Dictionary:
	var surface: Dictionary = {"actions": [], "triggers": [], "conditions": [], "expressions": [], "properties": []}
	if sheet == null:
		return surface
	var keys: Array = sheet.variables.keys()
	keys.sort()
	for key: Variant in keys:
		var descriptor: Variant = sheet.variables[key]
		if descriptor is Dictionary and bool((descriptor as Dictionary).get("exported", true)):
			(surface["properties"] as Array).append({
				"name": str(key),
				"type": str((descriptor as Dictionary).get("type", "Variant")),
				"default": (descriptor as Dictionary).get("default"),
				"attributes": (descriptor as Dictionary).get("attributes", {})
			})
	for function_entry: Variant in sheet.functions:
		if function_entry is EventFunction and (function_entry as EventFunction).expose_as_ace:
			var exposed: EventFunction = function_entry
			var param_names: PackedStringArray = PackedStringArray()
			for param: Variant in exposed.params:
				if param is ACEParam:
					param_names.append("%s: %s" % [(param as ACEParam).id, (param as ACEParam).type_name])
			(surface["actions" if exposed.return_type == TYPE_NIL else "expressions"] as Array).append({
				"name": exposed.ace_display_name if not exposed.ace_display_name.is_empty() else exposed.function_name.capitalize(),
				"category": exposed.ace_category,
				"params": ", ".join(param_names),
				"description": exposed.description
			})
	# Annotated GDScript blocks: signals -> triggers, funcs -> conditions/expressions.
	var annotation_regex: RegEx = RegEx.new()
	annotation_regex.compile("## @ace_(trigger|condition|expression)\\b")
	var name_regex: RegEx = RegEx.new()
	name_regex.compile("## @ace_name\\(\"([^\"]+)\"\\)")
	var symbol_regex: RegEx = RegEx.new()
	symbol_regex.compile("(?m)^(?:signal|func)\\s+([A-Za-z_][A-Za-z0-9_]*)")
	for row: Variant in sheet.events:
		if not (row is RawCodeRow):
			continue
		var chunks: PackedStringArray = (row as RawCodeRow).code.split("\n\n")
		for chunk: String in chunks:
			var kind_match: RegExMatch = annotation_regex.search(chunk)
			if kind_match == null:
				continue
			var symbol_match: RegExMatch = symbol_regex.search(chunk)
			if symbol_match == null:
				continue
			var shown_match: RegExMatch = name_regex.search(chunk)
			var bucket: String = kind_match.get_string(1) + "s"
			(surface[bucket] as Array).append({
				"name": shown_match.get_string(1) if shown_match != null else symbol_match.get_string(1).capitalize(),
				"category": "", "params": "", "description": ""
			})
	return surface

var _publish_preview_window: Window = null
var _publish_preview_text: RichTextLabel = null


## Shows what THIS sheet publishes - refreshed from the live model on every open, so
## renaming a function updates the surface immediately (no compile-and-reopen loop).
func open_publish_preview() -> void:
	if _dock._current_sheet == null:
		return
	if _publish_preview_window == null:
		_publish_preview_window = Window.new()
		_publish_preview_window.title = "Publish Preview - what other sheets will see"
		_publish_preview_window.size = Vector2i(440, 460)
		_publish_preview_window.close_requested.connect(func() -> void: _publish_preview_window.hide())
		_publish_preview_text = RichTextLabel.new()
		_publish_preview_text.bbcode_enabled = true
		_publish_preview_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var card: PanelContainer = EventSheetPopupUI.titled_card("Published surface", _publish_preview_text)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_publish_preview_window.add_child(EventSheetPopupUI.window_body(card))
		_dock.add_child(_publish_preview_window)
	_publish_preview_text.text = publish_surface_text(collect_publish_surface(_dock._current_sheet))
	EventSheetWindowPlacement.popup_centered(_publish_preview_window)


## Renders a publish surface as readable BBCode (also testable headless).
static func publish_surface_text(surface: Dictionary) -> String:
	var sections: PackedStringArray = PackedStringArray()
	for bucket: String in ["triggers", "conditions", "actions", "expressions", "properties"]:
		var entries: Array = surface.get(bucket, [])
		if entries.is_empty():
			continue
		sections.append("[b]%s[/b]" % bucket.capitalize())
		for entry: Dictionary in entries:
			var line: String = "  • %s" % EventSheetBBCodeLite.escape(str(entry.get("name", "")))
			if not str(entry.get("params", "")).is_empty():
				line += " (%s)" % EventSheetBBCodeLite.escape(str(entry.get("params")))
			if not str(entry.get("category", "")).is_empty():
				line += "   [%s]" % EventSheetBBCodeLite.escape(str(entry.get("category")))
			if bucket == "properties":
				line = "  • %s: %s = %s" % [EventSheetBBCodeLite.escape(str(entry.get("name"))), EventSheetBBCodeLite.escape(str(entry.get("type"))), EventSheetBBCodeLite.escape(str(entry.get("default")))]
			sections.append(line)
	if sections.is_empty():
		return "Nothing published yet - expose a function as an ACE, or annotate a signal with @ace_trigger."
	return "\n".join(sections)


## Markdown sections for a publish surface - shared by the pack README and the project
## vocabulary doc (EventSheetVocabularyDoc). `heading` sets the section level so callers
## can nest the sections under their own headings.
static func surface_markdown(surface: Dictionary, heading: String = "##") -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for section_pair: Array in [["Properties", "properties"], ["Triggers", "triggers"], ["Conditions", "conditions"], ["Actions", "actions"], ["Expressions", "expressions"]]:
		var entries: Array = surface.get(section_pair[1], [])
		if entries.is_empty():
			continue
		lines.append("")
		lines.append("%s %s" % [heading, str(section_pair[0])])
		for entry: Dictionary in entries:
			if str(section_pair[1]) == "properties":
				var attributes: Dictionary = entry.get("attributes", {}) if entry.get("attributes") is Dictionary else {}
				var note: String = str(attributes.get("tooltip", ""))
				lines.append("- `%s: %s` (default `%s`)%s" % [str(entry.get("name")), str(entry.get("type")), str(entry.get("default")), " - " + note if not note.is_empty() else ""])
			else:
				var ace_line: String = "- **%s**" % str(entry.get("name"))
				if not str(entry.get("params", "")).is_empty():
					ace_line += " (`%s`)" % str(entry.get("params"))
				if not str(entry.get("description", "")).is_empty():
					ace_line += " - %s" % str(entry.get("description"))
				lines.append(ace_line)
	return lines


## The pack README: name/tags/host, properties with attributes, the full ACE surface,
## and composition dependencies - generated so shared packs are documented by default.
static func generate_pack_readme(sheet: EventSheetResource) -> String:
	var surface: Dictionary = collect_publish_surface(sheet)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# %s" % sheet.custom_class_name)
	lines.append("")
	lines.append("An EventSheets behavior pack (editable `.tres` sheet + compiled `.gd` script -")
	lines.append("the script is plain GDScript and runs without the plugin).")
	if not sheet.addon_tags.is_empty():
		lines.append("")
		lines.append("**Tags:** %s" % ", ".join(sheet.addon_tags))
	if sheet.behavior_mode:
		lines.append("")
		lines.append("**Attach to:** a child of any `%s` node." % sheet.host_class)
	lines.append_array(surface_markdown(surface))
	if not sheet.includes.is_empty() or not sheet.uses_addons.is_empty() or not sheet.requires_behaviors.is_empty():
		lines.append("")
		lines.append("## Dependencies")
		for include_path: String in sheet.includes:
			lines.append("- includes `%s` (bundled)" % include_path.get_file())
		for uses_class: String in sheet.uses_addons:
			lines.append("- uses `%s` (owned helper instance)" % uses_class)
		for requires_class: String in sheet.requires_behaviors:
			lines.append("- requires a `%s` sibling behavior" % requires_class)
	lines.append("")
	return "\n".join(lines)


## One-click behavior attach: compiles the sheet's pair fresh, then parents a Node
## named after the sheet's class with the generated script under the host (owner set
## so the scene serializes it). A host-class mismatch warns in the message but still
## attaches - _get_configuration_warnings already surfaces it in-scene, and blocking
## would just re-route through the same manual steps. Returns {ok, message}.
static func attach_behavior(sheet: EventSheetResource, host: Node) -> Dictionary:
	if sheet == null or not sheet.behavior_mode:
		return {"ok": false, "message": "Attach to Node works on behavior sheets - set the Sheet Type first."}
	if host == null:
		return {"ok": false, "message": "Select a node in the Scene dock first."}
	# A script sheet IS its file: that is the script to attach. A resource sheet attaches the script it
	# compiles to beside itself.
	var script_path: String = sheet.external_source_path
	if script_path.is_empty() and sheet.resource_path.is_empty():
		return {"ok": false, "message": "Save the sheet first - the behavior attaches by its compiled script."}
	var compile_result: Dictionary = EventSheetCompiler.compile(sheet, script_path)
	if not bool(compile_result.get("success", false)):
		return {"ok": false, "message": load("res://addons/eventforge/failure_words.gd").compile_problem(compile_result, "The sheet doesn't compile.")}
	if script_path.is_empty():
		script_path = EventSheetCompiler._resolve_output_path(sheet, "")
	var behavior: Node = Node.new()
	behavior.name = sheet.custom_class_name if not sheet.custom_class_name.is_empty() else script_path.get_file().get_basename().to_pascal_case()
	behavior.set_script(load(script_path))
	# One step on Godot's own undo: Ctrl+Z in the scene takes the node out again.
	load("res://addons/eventforge/editor/undo_steps.gd").add_child_step(host, behavior,
		host.owner if host.owner != null else host,
		EventSheetL10n.translate("Attach %s to %s") % [behavior.name, host.name])
	var message: String = "Attached %s under %s." % [behavior.name, host.name]
	if ClassDB.class_exists(sheet.host_class) and not host.is_class(sheet.host_class):
		message += EventSheetL10n.agree_article(" Note: this behavior expects a %s host - it will warn in the scene." % sheet.host_class, sheet.host_class)
	return {"ok": true, "message": message}


## Test Bench: one click builds host + behavior scene from the CURRENT sheet and runs
## it - verify a behavior without hand-building a scene. The scene builder is the
## testable core; running needs the editor.
func open_test_bench() -> void:
	if _dock._current_sheet == null or not _dock._current_sheet.behavior_mode:
		_dock._set_status("Test Bench drives behavior sheets - set the type to Behavior first.", true)
		return
	var bench_error: String = build_test_bench(_dock._current_sheet, "res://.eventsheets_test_bench.tscn")
	if not bench_error.is_empty():
		_dock._set_status(bench_error, true)
		return
	if Engine.is_editor_hint() and _dock.is_inside_tree():
		EditorInterface.play_custom_scene("res://.eventsheets_test_bench.tscn")
		_dock._set_status("Test Bench running - Live Values shows the behavior's variables if enabled.")


## Builds + saves the bench scene (host of host_class + the compiled behavior child).
## Returns "" or the user-facing problem.
func build_test_bench(sheet: EventSheetResource, scene_path: String) -> String:
	var host_class: String = sheet.host_class if ClassDB.class_exists(sheet.host_class) else "Node2D"
	var bench_script_path: String = scene_path.get_basename() + ".gd"
	if not sheet.external_source_path.is_empty() and _dock != null and sheet == _dock._current_sheet and not _dock._dirty:
		# Nothing unsaved: the file itself is the behaviour to try.
		_remove_old_copy(bench_script_path, sheet.external_source_path)
		bench_script_path = sheet.external_source_path
	else:
		var compile_result: Dictionary = EventSheetCompiler.compile(sheet, bench_script_path)
		if not bool(compile_result.get("success", false)):
			return "Test Bench: the sheet doesn't compile (%s)." % str(compile_result.get("errors"))
		_drop_class_name(bench_script_path)
	var script: Script = load(bench_script_path) as Script
	# A script Godot read while it had an error is still held broken after the file is mended.
	if script != null and str(script.get_instance_base_type()).is_empty():
		script.source_code = FileAccess.get_file_as_string(bench_script_path)
		script.reload(true)
	if script == null or str(script.get_instance_base_type()).is_empty():
		return "Test Bench: the sheet doesn't compile (%s)." % bench_script_path.get_file()
	var host: Node = ClassDB.instantiate(host_class)
	host.name = "BenchHost"
	var behavior: Node = Node.new()
	behavior.name = sheet.custom_class_name if not sheet.custom_class_name.is_empty() else "Behavior"
	behavior.set_script(script)
	host.add_child(behavior)
	behavior.owner = host
	var packed: PackedScene = PackedScene.new()
	if packed.pack(host) != OK:
		host.queue_free()
		return "Test Bench: couldn't pack the scene."
	var save_error: Error = ResourceSaver.save(packed, scene_path)
	host.queue_free()
	return "" if save_error == OK else "Test Bench: %s" % load("res://addons/eventforge/failure_words.gd").save_failed(scene_path, save_error)


## The bench's copy goes without its class name: the saved script has that name in the project already, and
## Godot loads no second script of the same name.
static func _drop_class_name(script_path: String) -> void:
	var named: RegEx = RegEx.create_from_string("(?m)^class_name[ \\t]+\\w+[ \\t]*")
	var source: String = FileAccess.get_file_as_string(script_path)
	var file: FileAccess = FileAccess.open(script_path, FileAccess.WRITE)
	if file != null:
		file.store_string(named.sub(source, ""))
		file.close()
		load("res://addons/eventforge/safe_file.gd").tell_godot(script_path)


## A copy an older bench left behind may hold the behaviour's class name, which keeps the behaviour itself
## from loading: it goes, and the project reads both files again.
static func _remove_old_copy(copy_path: String, script_path: String) -> void:
	if not FileAccess.file_exists(copy_path):
		return
	for leftover: String in [copy_path, copy_path + ".uid"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(leftover))
	if Engine.is_editor_hint():
		for path: String in [copy_path, script_path]:
			EditorInterface.get_resource_filesystem().update_file(path)
