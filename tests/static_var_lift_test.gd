# EventForge - a class-level `static var` opens as a first-class editable variable row instead of a
# verbatim block. On emit, LocalVariable.is_static emits `static var` in the plain-var branch (mutually
# exclusive with @export/@onready/const); on lift, `_try_lift_variable` strips a `static ` prefix (mirroring
# @onready) and flags is_static, gated by the existing emit-and-compare so a static var that cannot re-emit
# to its exact source (e.g. an untyped `static var x = 5`) degrades to a verbatim block, never corrupt.
@tool
class_name StaticVarLiftTest
extends RefCounted


const SUPPORT := preload("res://tests/support.gd")


static func run() -> bool:
	var ok: bool = true

	# ── Forward emit ──
	var count_var: LocalVariable = LocalVariable.new()
	count_var.name = "count"
	count_var.type_name = "int"
	count_var.default_value = 0
	count_var.is_static = true
	ok = _check("a static int var emits `static var`",
		EventSheetCompiler._emit_tree_variable_line(count_var), "static var count: int = 0") and ok

	var origin_var: LocalVariable = LocalVariable.new()
	origin_var.name = "origin"
	origin_var.type_name = "Vector2"
	origin_var.default_value = "Vector2.ZERO"
	origin_var.expression_default = true
	origin_var.is_static = true
	ok = _check("a static expression-default var emits verbatim",
		EventSheetCompiler._emit_tree_variable_line(origin_var), "static var origin: Vector2 = Vector2.ZERO") and ok

	# A non-static var is unchanged (regression guard on the shared else-branch).
	var plain_var: LocalVariable = LocalVariable.new()
	plain_var.name = "count"
	plain_var.type_name = "int"
	plain_var.default_value = 0
	ok = _check("a non-static var emits a plain `var` (no leaked static)",
		EventSheetCompiler._emit_tree_variable_line(plain_var), "var count: int = 0") and ok

	# ── Reverse round-trip: two static vars lift to editable rows and re-emit exactly ──
	var src: String = "@tool\nextends Node\n\nstatic var count: int = 0\nstatic var origin: Vector2 = Vector2.ZERO\n"
	var imported: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(src)
	var statics: Array = _static_vars(imported)
	ok = _check("both static vars lifted to editable rows", statics.size(), 2) and ok
	if statics.size() == 2:
		ok = _check("the first lifted var is flagged static", (statics[0] as LocalVariable).is_static, true) and ok
		ok = _check("the first lifted var keeps its name", (statics[0] as LocalVariable).name, "count") and ok
	imported.external_source_path = "user://sv_rt.gd"
	var roundtrip: String = str(EventSheetCompiler.compile(imported, "user://sv_rt.gd").get("output", ""))
	ok = _check("the static vars round-trip byte-identically", roundtrip == src, true) and ok
	if roundtrip != src:
		print("  --- src ---\n%s\n  --- rt ---\n%s" % [src, roundtrip])

	# ── Regression: a plain var still lifts, not flagged static ──
	var plain_src: String = "@tool\nextends Node\n\nvar count: int = 0\n"
	var plain_imported: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(plain_src)
	var plain_lifted: Array = _all_local_vars(plain_imported)
	ok = _check("a plain var still lifts", plain_lifted.size(), 1) and ok
	if plain_lifted.size() == 1:
		ok = _check("a plain var is NOT flagged static", (plain_lifted[0] as LocalVariable).is_static, false) and ok

	# ── A static var with an inline setter tail is read as a property: the row holds the setter's body, so the
	# accessor is not orphaned and the `0:` is not taken for a default. ──
	var setter: String = "@tool\nextends Node\n\nstatic var health: int = 0:\n\tset(value):\n\t\thealth = value\n"
	var setter_imported: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(setter)
	var setter_vars: Array = _all_local_vars(setter_imported)
	ok = _check("a static var with a setter tail lifts as a property that keeps its setter",
		[setter_vars.size(), (setter_vars[0] as LocalVariable).is_static, (setter_vars[0] as LocalVariable).default_value, (setter_vars[0] as LocalVariable).setter_body] \
		if setter_vars.size() == 1 else [setter_vars.size()], [1, true, 0, "health = value"]) and ok
	setter_imported.external_source_path = "user://sv_setter.gd"
	ok = _check("the setter-property static var round-trips byte-identically",
		str(EventSheetCompiler.compile(setter_imported, "user://sv_setter.gd").get("output", "")) == setter, true) and ok

	# ── An untyped `static var x = 5` lifts too: the row takes int from the value, the file keeps no type ──
	var untyped: String = "@tool\nextends Node\n\nstatic var x = 5\n"
	var untyped_imported: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(untyped)
	var untyped_vars: Array = _static_vars(untyped_imported)
	var untyped_reading: Array = [untyped_vars.size()]
	for untyped_var: Variant in untyped_vars:
		untyped_reading.append_array([(untyped_var as LocalVariable).type_name, (untyped_var as LocalVariable).untyped])
	ok = _check("an untyped static var lifts with the type its value implies", untyped_reading, [1, "int", true]) and ok
	untyped_imported.external_source_path = "user://sv_untyped.gd"
	ok = _check("the untyped static var round-trips byte-identically",
		str(EventSheetCompiler.compile(untyped_imported, "user://sv_untyped.gd").get("output", "")) == untyped, true) and ok

	ok = _reads_as_shared_by_every_object() and ok
	return ok


## A `static var` belongs to the CLASS, so the row says so: "Static number spawned = 0  shared by
## every Player". Reading a static var as an ordinary variable hides the one thing about it that
## matters - that every object of the type reads and writes the same value.
static func _reads_as_shared_by_every_object() -> bool:
	var ok: bool = true
	var source: String = "@tool\nclass_name StaticReadingProbe\nextends Node\n\nstatic var spawned: int = 0\nvar hp: int = 3\n"
	var sheet: EventSheetResource = EventSheetGDScriptImporter.new().import_external_source(source)
	sheet.external_source_path = "user://static_reading_probe.gd"
	sheet.read_only = true
	var view: EventSheetViewport = EventSheetViewport.new()
	view.set_ace_registry(EventSheetACERegistry.new())
	view.set_sheet(sheet)
	view.set_reading_mode(true)
	var static_texts: PackedStringArray = PackedStringArray()
	var plain_texts: PackedStringArray = PackedStringArray()
	var walked: Array[EventRowData] = []
	for entry: Dictionary in view.get_flat_rows():
		_collect_rows(entry.get("row"), walked)
	for row: EventRowData in walked:
		if not (row.source_resource is LocalVariable):
			continue
		var texts: PackedStringArray = PackedStringArray()
		for span: EventSheetSemanticSpan in row.spans:
			texts.append(span.text)
		if (row.source_resource as LocalVariable).is_static:
			static_texts = texts
		else:
			plain_texts = texts
	ok = _check("a static var reads as Static, and says who shares it",
		static_texts, PackedStringArray(["x", "Static", "whole number", "spawned", "=", "0", "shared by every StaticReadingProbe",
		"static var spawned: int = 0"])) and ok
	ok = _check("an ordinary variable reads with its own scope word and none of the static note",
		plain_texts, PackedStringArray(["x", "Instance", "whole number", "hp", "=", "3", "var hp: int = 3"])) and ok
	view.free()
	return ok


static func _collect_rows(row: Variant, into: Array[EventRowData]) -> void:
	if not (row is EventRowData):
		return
	into.append(row as EventRowData)
	for child: EventRowData in (row as EventRowData).children:
		_collect_rows(child, into)


static func _static_vars(sheet: EventSheetResource) -> Array:
	var out: Array = []
	for ev: Variant in sheet.events:
		if ev is LocalVariable and (ev as LocalVariable).is_static:
			out.append(ev)
	return out


static func _all_local_vars(sheet: EventSheetResource) -> Array:
	var out: Array = []
	for ev: Variant in sheet.events:
		if ev is LocalVariable:
			out.append(ev)
	return out


static func _check(label: String, actual: Variant, expected: Variant) -> bool:
	return SUPPORT.check("static_var_lift_test", label, actual, expected)
