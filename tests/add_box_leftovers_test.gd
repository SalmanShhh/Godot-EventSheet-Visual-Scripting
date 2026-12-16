@tool
extends RefCounted

# Three leftovers of typing GDScript into the editor: a wait typed as `await ...` is read as the Wait
# row (it opened a target prompt, being searched for as words), a lone `enum` pasted from the clipboard
# is GDScript to paste ("Clipboard is empty" before), and the practice window numbers its event the way
# the sheet does instead of 1.

const SUPPORT := preload("res://tests/support.gd")
const P := "add_box_leftovers_test"
const CLIPBOARD := preload("res://addons/eventsheet/editor/dock/clipboard.gd")


static func run() -> bool:
	var registry: EventSheetACERegistry = EventSheetACERegistry.new()
	registry.refresh_from_sources([], true)
	var waited: Dictionary = EventSheetCodeLine.read("await get_tree().create_timer(0.2).timeout", registry, false)
	var wait_id: String = ""
	if waited.get("definition") != null:
		wait_id = (waited["definition"] as ACEDefinition).id
	var viewport: EventSheetViewport = EventSheetViewport.new()
	viewport.set_figure_mode(true)
	var sheet: EventSheetResource = EventSheetResource.new()
	var event: EventRow = EventRow.new()
	event.trigger_provider_id = "Core"
	event.trigger_id = "OnReady"
	sheet.events.append(event)
	viewport.event_number_base = 4
	viewport.set_sheet(sheet)
	var rows: Array = viewport.rows_for_resources([sheet.events[0]]).get("rows", [])
	var shown_number: int = (rows[0] as EventRowData).event_number if not rows.is_empty() else -1
	viewport.free()
	return SUPPORT.pins(P, [
		["an await line counts as code", EventSheetCodeLine.looks_like_code("await get_tree().create_timer(0.2).timeout"), true],
		["and reads as the row that waits", [str(waited.get("kind", "")), wait_id], ["row", "Wait"]],
		["a node's signal waited on counts as code", EventSheetCodeLine.looks_like_code("await $Tween.finished"), true],
		["await and a single word stays a search", EventSheetCodeLine.looks_like_code("await heal"), false],
		["a lone enum line is GDScript to paste", CLIPBOARD._looks_like_gdscript("enum State {IDLE, RUN}"), true],
		["a lone const line is GDScript to paste", CLIPBOARD._looks_like_gdscript("const SPEED = 4"), true],
		["plain words are still not GDScript", CLIPBOARD._looks_like_gdscript("heal the player"), false],
		["the practice canvas numbers its event as the sheet does", shown_number, 4],
	])
