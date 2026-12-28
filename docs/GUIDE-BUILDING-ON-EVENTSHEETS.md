# Building on EventSheets

Everything an extension needs lives in **one class: `EventSheets`** (`addons/eventsheet/api/eventsheets.gd`). It is all static, so any `@tool` script, editor plugin, or test can call it with zero setup: register new vocabulary, drive the live editor, use the compiler and importer as plain services, or plug into the Project Doctor. Every method on it is a compatibility promise, the same covenant `ace_id`s and codegen templates carry: shapes are stable once shipped, new capabilities get added, existing ones are never renamed. The plugin dogfoods this API itself (the region collapse commands in the Command Palette and the MCP server's compile and import tools go through it), so the extension path is the exact path the built-ins take.

![Vocabulary registered through the EventSheets API appears in the picker exactly like the built-ins - same live search, Favorites and Recent rails on the left, and a description of the selected entry with the GDScript it ships as under In code](previews/editor-ace-picker.png)

## Table of Contents

1. [What You Can Build](#1-what-you-can-build)
2. [The One-Minute Tour](#2-the-one-minute-tour)
3. [Vocabulary Services](#3-vocabulary-services)
4. [Editor Services](#4-editor-services)
5. [Codegen Services](#5-codegen-services)
6. [Project Health Services](#6-project-health-services)
6b. [Localisation Services](#6b-localisation-services)
6c. [Save Support Services](#6c-save-support-services)
6d. [Manual, Reading and Snippet Services](#6d-manual-reading-and-snippet-services)
7. [Full Reference](#7-full-reference)
8. [Use Cases](#8-use-cases)
9. [Testing Your Extension](#9-testing-your-extension)
10. [Tips and Common Mistakes](#10-tips-and-common-mistakes)

---

## 1. What You Can Build

- **A vocabulary pack from another plugin.** Your editor plugin registers a provider script and a custom block kind in its `_enter_tree()`; EventSheets users get your vocabulary and rows with no files copied anywhere.
- **A Command Palette power tool.** "Sort events by trigger", "Insert my team's standard header", "Renumber TODO comments": register a command, mutate the sheet through `edit()`, and it lands as one undo step.
- **A sheet linter or codemod.** Walk `current_sheet().events`, rewrite what you find inside `edit()`, report through `set_status()`.
- **Headless tooling.** A CI script that compiles every sheet in a project, or byte-verifies that hand-edited GDScript still round-trips, using `echo()` / `compile()` / `round_trips()` with no editor open at all.
- **A custom emission you can trust.** Building a block kind or tweaking what your pack emits? `round_trips(source)` is the same gate every built-in lift must pass; put it in your own tests.
- **A health check that ships with your pack.** Your dialogue pack knows what a broken dialogue setup looks like ("this .dialogue file is referenced but missing"). Register a Doctor check and the warning appears in the Doctor panel, the CLI, CI and MCP, right next to the built-in checks.

## 2. The One-Minute Tour

```gdscript
@tool
extends EditorPlugin


func _enter_tree() -> void:
	# Add vocabulary: this script's methods/signals/@exports become ACEs.
	EventSheets.register_provider_script("res://addons/my_pack/my_provider.gd")

	# Add an editor command: one undo step, refresh and dirty-mark handled.
	EventSheets.register_palette_command("Add Session Header", func() -> void:
		EventSheets.edit("Add Session Header", func(sheet: EventSheetResource) -> void:
			var comment: CommentRow = CommentRow.new()
			comment.text = "Session: %s" % Time.get_date_string_from_system()
			sheet.events.insert(0, comment))
		EventSheets.set_status("Header added."))


func _exit_tree() -> void:
	EventSheets.unregister_palette_command("Add Session Header")
```

That is the whole integration surface: no dock lookups, no signal wiring, no internal paths.

## 3. Vocabulary Services

These add words to the event sheet language. They work with or without the editor open.

| Method | What it does |
|--------|----------------|
| `register_provider_script(path)` | A `class_name` script becomes an ACE provider for every sheet, for the session; no sheet is edited (`add_provider_to_sheet(path)` records it in the open sheet instead) (it only has to be instantiable; `@tool` is optional and needed only when the script's own code should run in the editor): public methods, signals, and `@export` vars become actions, conditions, expressions, and triggers. Annotate with `@ace_*` doc tokens or a static `_eventforge_register(reg)` hook (both dialects are covered in [GUIDE-CUSTOM-ACES.md](GUIDE-CUSTOM-ACES.md)). |
| `register_block_kind(kind)` | A new NON-ACE row type (markers, notes, data tables). The kind gets the Add menu, palette, edit dialog, compile and lift wiring for free; the contract is in [GUIDE-CUSTOM-BLOCKS.md](GUIDE-CUSTOM-BLOCKS.md). |
| `simple_block_kind(config)` | Build a whole block kind from a Dictionary (an `emit` template with `{field}` placeholders, a `summary` template, a `fields` schema) with NO subclassing. Forward emission works immediately; reverse recovery is opt-in via a `lift` Callable, else the block re-imports as a verbatim GDScript block. Pass the result to `register_block_kind()`. |
| `find_ace(provider_id, ace_id)` | Look a definition up in the live registry (editor only). Definitions are session-cached and shared: treat them as IMMUTABLE, bake changes into row copies. |
| `class_vocabulary(target_class)` | Reflect ANY class (engine or `class_name` script) into browsable ACE definitions on demand: methods classify by return type, signals become triggers, properties become Set/Get pairs. |

## 4. Editor Services

These drive the live editor. They require the EventSheet dock to be open and no-op safely otherwise (`null` / `false` returns), so the same script works headless.

**The one rule of mutation:** all sheet changes go through `edit(label, mutation)`. Your callable receives the live `EventSheetResource`; the whole change becomes ONE undo step named `label`, and the API refreshes the rows and marks the sheet dirty for you. The edit is **atomic**: if your callable hits a script error the sheet is put back exactly as it was, no undo step is added, the status line says so and `edit()` returns `false`. It is **not nestable**: an `edit()` called from inside another edit's callable is refused (the status line says why, `false` comes back, nothing is applied), so make both changes in the outer callable. The undo funnel's commit REPLACES resources with snapshot duplicates, so never cache a row or resource across calls: re-fetch from `current_sheet()` every time. Return `false` from the mutation to say "nothing changed" (no undo step gets created).

```gdscript
# A codemod: upper-case every comment row. One undo step, re-fetch built in.
EventSheets.edit("Shout Comments", func(sheet: EventSheetResource) -> bool:
	var changed: bool = false
	for row: Resource in sheet.events:
		if row is CommentRow:
			(row as CommentRow).text = (row as CommentRow).text.to_upper()
			changed = true
	return changed)
```

Palette commands are the discoverability seam: `register_palette_command(title, action)` puts your tool in Godot's own Command Palette (Ctrl+Shift+P), listed under EventSheets next to the plugin's commands (re-register the same title to replace it, `unregister_palette_command(title, category)` to remove it). Registration works even before a dock exists, and `palette_commands()` keeps listing every entry.

**Asset drops.** Files dragged from the FileSystem dock onto the sheet canvas become pre-filled rows, and the mapping is a registry you can extend. `register_asset_drop_handler(extensions, build)` takes a builder `build(asset_path: String, target_event: Resource) -> Resource`; registering it also lights up the drop cursor for those extensions with no other wiring. Return an `ACEAction` and it joins the event row the file landed on (or a fresh On Ready event on an empty-space drop) - an effect is always an action. Return any other row resource (a preload `CustomBlockRow`, a `RawCodeRow`) and it lands at the sheet's top level as a declaration. Return `null` to decline. The built-ins run through this same seam: scenes spawn, sounds play, images and `.tres`/`.res`/`.gd` become preload blocks (a `const` that compiles on any host), and JSON loads into a variable (auto-declared so the sheet always compiles). Registering a handler registers the built-ins first, so retargeting a built-in extension wins (last registration wins). The dock never lets a dropped preload redefine an existing name (deduped by path, suffixed on clash).

```gdscript
# A .dialogue file starts a conversation when dropped on an event.
EventSheets.register_asset_drop_handler(PackedStringArray(["dialogue"]),
	func(asset_path: String, _target: Resource) -> Resource:
		return EventSheets.builtin_action("SetVar", {"var_name": "conversation", "value": "load(%s)" % ("\"%s\"" % asset_path)}))
```

Two helpers do the heavy lifting inside a builder: `builtin_action(ace_id, params)` builds a picker-identical action from any built-in Core descriptor (`{uid}` baked fresh), and `preload_block_for(asset_path)` builds a `const Name := preload("res://...")` Custom Block row with a safe constant name.

### The dialog toolkit

A dialog your pack opens should look like a dialog the plugin opens. `EventSheetPopupUI` is the one place that shape lives: `titled_card(title, content)`, `panel_section(content)` and `form_row(label_text, field)` build the chrome, and these four build the parts that explain themselves.

| Helper | What it is |
|---|---|
| `help_strip(heading, body, reads_as := "", in_code := "") -> HelpStrip` | THE explanatory foot. Exactly one per dialog: it describes whatever is focused right now, instead of a hint label under every field. Parent it last |
| `code_noted_option(dropdown, code_for_index := Callable()) -> Control` | wraps an `OptionButton` so the GDScript form of the current choice sits muted beside it (`≤  at most` shows `<=`). Returns the dropdown UNCHANGED when every item already shows its own value, so you can wrap unconditionally. Pass `code_for_index` when the stored value is not the whole truth |
| `option_code_text(dropdown, code_for_index := Callable()) -> String` | that note's text, computed without a widget tree - what a test pins |
| `autocomplete_combo(edit, suggestions_provider, note_provider := Callable()) -> MenuButton` | the ▾ picker beside a free-text field. `note_provider(suggestion) -> String` adds the line that explains each choice (an input action's keys, how many nodes are in a group); the pick still inserts the bare value. `suggestion_item_text(suggestion, note_provider)` composes one such line |

The strip is four parts in reading order: a heading naming the focused thing, a paragraph, a **Reads as** line showing the row the choices will write, and an **In code** line showing the line the compiler will emit. Either reading line hides when its text is empty, so a dialog with no code behind it never shows an empty caption.

```gdscript
var strip := EventSheetPopupUI.help_strip()
dialog_body.add_child(strip)

# Focusing (or hovering) a control makes the strip describe it.
strip.follow(name_edit, "Name", "What the row will call this. Letters, digits and _.")

# A dropdown describes each choice BEFORE it is picked - arrowing the open list is enough.
strip.follow_option(scope_option, func(index: int) -> Dictionary:
	if index == 0:
		return {"heading": "Scope · Instance", "body": "One per Player, saved with the scene."}
	return {})   # an empty answer (a separator) leaves the strip as it is

# The dialog owns the reading lines, because only it knows what its fields add up to.
strip.set_reading("Instance whole number hp = 100", EventSheets.row_code_line(preview_variable))

# And when something is wrong, the strip says so in its own voice, with the answer beside it.
strip.show_note("Unknown variable", "This sheet has no hpp.", EventSheetPopupUI.HelpStrip.TONE_ERROR,
	[{"text": "Use hp", "pressed": func() -> void: name_edit.text = "hp"}])
```

`probe_help_dialog(node) -> Dictionary` reads a BUILT dialog back: `strips` (one, or the shape is broken), `fields`, `wired`, `unwired` (the focusable fields the strip was never told to follow, by name), `follows_focus` (true when focusing each wired field in turn actually changes what the strip says), and the two reading lines as the reader sees them. It delivers focus by emitting `focus_entered` rather than grabbing it, so it runs in a headless test with no display server. Point it at your own dialog and the same gate the shipped ones pass applies to it:

```gdscript
var probe := EventSheetPopupUI.probe_help_dialog(my_dialog_body)
assert(probe["strips"] == 1 and probe["unwired"].is_empty() and probe["follows_focus"])
```

`show_note(heading, body, tone := TONE_NORMAL, fixes := [])` is the shape to call: it sets the heading, the paragraph, the tone (`TONE_NORMAL` / `TONE_WARNING` / `TONE_ERROR`, which recolour the heading) and the one-click fixes together, so a red heading from the last field can never stand over this field's description. The strip's current `tone` is readable, so a test pins the state without sampling a colour.

### Completion

`completions_for(sheet, field_kind, prefix)` is THE list of names a field can hold, ranked best first. The expression boxes, the value you double-click inside a row, the name fields, the type fields and the file fields all ask this one call, which is why they all behave the same and why there is only one set of keys to learn (Tab or Enter accepts, Escape keeps what was typed, Up and Down move).

```gdscript
EventSheets.completions_for(EventSheets.current_sheet(), "expression", "health + ma")
# -> [{"text": "max()", "detail": "built-in · max(a, b, ...) - the largest", "kind": "builtin"}, ...]
```

`text` is what accepting inserts, `detail` is the line shown beside it, and `kind` is a stable id naming what sort of thing it is: `variable`, `member`, `function`, `signal`, `group`, `action`, `node`, `class`, `file`, `dial`, `enum`, `builtin`.

**`field_kind` is your parameter's own `hint`**, so a parameter you ship with `"hint": "input_action"` completes against the project's Input Map with no wiring at all, and one carrying a hint nobody knows completes with nothing - an ordinary typed field, never somebody else's list. Three kinds have no hint behind them and are named directly (`"function_name"`, `"class_name"`, `"file"`), and a kind may carry an argument after a colon exactly as the hints do: `"file:PackedScene"`, `"enum_value:State"`. For `"expression"` pass the whole text BEFORE THE CARET - `hp.` and `hp` want different answers, and only that can tell them apart.

| Helper | What it is |
|---|---|
| `completions_for(sheet, field_kind, prefix := "") -> Array[Dictionary]` | the ranked entries for one field |
| `register_completion_source(field_kind, source: Callable)` | answer a kind of your own, or sharpen one the plugin already answers. `source(sheet, field_kind) -> Array` may return entries or plain Strings; it is asked BEFORE the built-in, and its answer is cached like one |
| `unregister_completion_source(field_kind)` | remove it again |
| `attach_completions(field: LineEdit, field_kind) -> EventSheetCompletionPopup` | ride the popup on a field of your own dialog, with the same keys and the current sheet as context |

A source is asked ONCE per sheet and only filtered afterwards, so it is free to be slow - it runs when a field of that kind is first completed, never on a keystroke. Built lists are dropped when the sheet is edited and when the editor's filesystem changes, which are the only two things that can change an answer.

## 5. Codegen Services

The compiler and importer as plain services, dock-free, usable from tests and CI:

```gdscript
# GDScript in, sheet out, the compiled text back - and nothing written anywhere.
var sheet: EventSheetResource = EventSheets.open_gd_as_sheet(source_text)
var result: Dictionary = EventSheets.echo(sheet)
print(result["output"])       # the emitted GDScript
print(result["success"])      # plus "errors", "warnings", "source_map"

# The byte gate as a one-liner: does import -> re-emit reproduce the source exactly?
assert(EventSheets.round_trips(source_text))
```

**Which call writes.** `echo(sheet)` only returns the text; it never touches a file. `compile(sheet, output_path := "")` WRITES: with a path it writes that file; with no path on a sheet that has a file it writes that sheet's own script, after taking the same backup a Save takes (restore it from Tools > Sheet Backups); with no path on a sheet that has no file it writes nothing and says so in `"warnings"`. Reach for `echo()` whenever you only want to look at, count or compare the code.

**A script that is not the sheet's own is never written over.** A sheet saved as a resource (a `.tres`) writes `<name>_generated.gd` beside itself, and `<name>.gd` when a tool sheet is run. When `compile()` is left to pick that file (no path, or the file beside the sheet), it writes there only if the file is missing or provably the plugin's own output for this sheet: the compiler's banner on the first line and a `# Source:` line naming this sheet, the header every plugin version has written, so a script an older version made is recognised too. A script of your own, or one another sheet made, is left byte for byte as it was, and the result reports failure the way it always does: `"success"` is `false`, `"errors"` holds one plain sentence naming the file and what to do (rename the sheet or the script), `"refused_path"` holds that file's path, and `"output"` still holds the code that would have been written. A script that names a sheet that no longer exists, or a sheet in another folder (a copied folder), is a stale copy the plugin made and is refreshed; only two sheets that write to the same file name (`door.tres` and `door.res`) claim one script. A path you pass for a script that is the sheet itself (Save As script, a pack, a banner-less write) is your decision and is written as asked.

`open_gd_as_sheet()` is the same lift the editor uses when you open a `.gd` file: everything liftable lifts, everything else stays a verbatim block, and nothing can be corrupted. `round_trips()` is the covenant check itself; if your custom block kind or provider changes emission, pin it with this in a test.

### The Inspector toolkit

The rich-inspector system (drawers, decor, grouping, ranges) is a service too, so your dialogs and tools show the SAME previews the editor does:

```gdscript
# The live Inspector mock (decor, group heading, widget miniature, plain sentence) as a Control.
var attrs: Dictionary = {"range": {"min": "0", "max": "100"}, "drawer": "progress_bar", "header": "Combat"}
my_panel.add_child(EventSheets.build_inspector_preview("armour", "int", "10", attrs))

# The same choices as one sentence (tooltips, logs, docs):
print(EventSheets.describe_inspector("int", attrs))

# ALL the GDScript a variable compiles to - its "Ships as:" truth, every line of it:
print(EventSheets.variable_code(my_local_variable))

# ONE line of it - the line a row stands for, which the sheet echoes at that row's right edge. One call for any row
# an extension draws: a variable answers its declaration (never the doc comment or the
# @export_group header above it), a Custom Block row the last line its kind emits, a group the
# `# @ace_group(...)` line it declares itself on - and a group's line names its parent, so pass
# the sheet for one.
print(EventSheets.row_code_line(my_local_variable))     # var hp: int = 100
print(EventSheets.row_code_line(my_block_row))          # #region Movement
print(EventSheets.row_code_line(my_group, sheet))       # # @ace_group(uid="combat", name="Combat")

# Drawing MANY group heads asks for the whole map once instead - the same walk, done once.
var group_lines := EventSheets.group_declaration_lines(sheet)
for group in group_lines:
	print(group_lines[group])  # # @ace_group(uid="combat", name="Combat")

# The operator table the sheet's own comparison rows read through, so a pack's rows can say the
# question the same way: the glyph a reader sees, and the opposite an invert would write.
print(EventSheets.comparison_glyph("<="))        # ≤
print(EventSheets.opposite_operator("<="))       # >

# Who owns each variable the sheet can name, and how a row spells it. One list, derived once:
# this object's own variables first, then the globals it reaches for, then the locals in scope.
var variables := EventSheets.sheet_variables(sheet)
print(EventSheets.variable_owner(variables, "hp"))          # Player
print(EventSheets.variable_owner(variables, "Game.Score"))  # Game
print(EventSheets.variable_sentence(variables[0]))          # Instance whole number hp = 100
```

## 6. Project Health Services

The Project Doctor audits every sheet in the project (stale generated outputs, compile failures, debug residue, wiring gaps, vocabulary hygiene) and reports through the dock's Tools menu, the headless CLI, CI and the MCP `run_doctor` tool. The API gives you both directions:

```gdscript
# Run the whole audit (dock-free; usable from CI scripts and tests).
var report: Dictionary = EventSheets.doctor()
print("%d error(s), %d warning(s)" % [report["errors"], report["warnings"]])

# Ship your own check: it runs after the built-ins, everywhere the Doctor runs.
EventSheets.register_doctor_check("my_pack.missing_tables", func(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if _uses_my_pack_without_a_table(sheet_path):
			findings.append({"severity": "warning", "check": "my_pack.missing_tables",
				"path": sheet_path, "message": "Uses my_pack but defines no drop table."}))
```

A check receives every non-template sheet path plus the shared findings array, and appends findings shaped `{"severity": "error"|"warning"|"info", "check": <your id>, "path": ..., "message": ...}`. Severity decides consequence: errors fail CI, warnings fail `--strict` CI, infos are advisory. The Doctor covenant applies to your check too: **never write inside res://** (verification work goes to `user://` temporary files). Re-registering an id replaces the previous check, so plugin reloads never duplicate; `unregister_doctor_check(id)` removes it.

Two corpora are worth knowing about. `EventSheets.project_scripts()` is the audit's own: every `.gd` outside `addons/`, minus the folders the project declared through `eventsheets/doctor/skipped_folders`. It is the list to scan when the failure lives in emitted code, because `sheet_paths` finds only `.tres` sheets while `.gd` is the default format, and it is the right list for a check because a finding about a folder the reader declared uninteresting is noise. Reach past it only when your check would be **wrong** rather than merely noisy about a file it cannot see - a name that must be unique across the whole project, say - and say so in the code. And when a check is about a resource being **shared**:

```gdscript
# Which OTHER scenes load this file. One indexed scan of the project, shared by everything
# that asks, dropped whole when the editor's filesystem signal fires.
var elsewhere: PackedStringArray = EventSheets.scenes_using_resource(
	"res://art/goblin_burn.tres", "res://levels/cave.tscn")
```

A `.tres` is one object at run time, so a material, an environment or a curve written from a row is written for everything holding the same file - which is the failure behind several of the shipped checks. Ask this rather than walking the scenes yourself: the first call blocks until the scan finishes, every call after it is a table lookup, and nobody pays for a second scan.

The same scan answers "who else calls this function", which is what a function's head band says and what a rename has to say before it changes anything:

```gdscript
# Every project script that calls a function of this name, leaving out the file asking.
var callers: PackedStringArray = EventSheets.scripts_calling("take_damage", "res://player.gd")
```

The match is **by name**, and anything showing the answer should say so: reading the types instead would need the whole project's inference to be right, and being quietly wrong about who calls a function is worse than being plainly approximate. A file listed here may be calling a different function that happens to share the name - which is exactly why the plugin lists them and renames nothing outside a sheet.

## 6b. Localisation Services

The editor UI translates through one shared layer (see the "Translating the editor into your
language" guide for the drop-in CSV format). Anything you show through a Control translates
automatically - the dock's translation domain covers your dialogs and buttons too. For strings
you draw or format yourself, route them through the API and they localise the day someone
provides a translation (a pass-through in the default English):

```gdscript
# Translate any display string (English default; falls back to the source text).
canvas.draw_string(font, position, EventSheets.translate("Nothing selected"))

# Ship translations WITH your pack - your ACE display names and Custom Block titles are
# looked up through the same layer in the picker and menus.
EventSheets.register_translation_file("res://addons/my_pack/translations/my_pack.csv")
```

Never translate ids (`ace_id`, `kind_id`, provider ids): they are compatibility contracts.
Display strings only.

## 6c. Save Support Services

A node joins the project's save system by exposing two plain methods - `save_state() -> Dictionary` and `load_state(state)` - which the Save System duck-types (no base class, no registration). These services let your extension GENERATE that seam, detect it, and preview how a snapshot lands on disk. They are dock-free, so a build tool or a test can use them. The built-in **Save Studio** is written entirely on this surface, so anything it does, your tooling can do too.

```gdscript
# Generate the seam pair for a set of fields (keys drop a leading underscore, collections
# deep-copy, loads coerce by type and tolerate a missing key). Paste the result into a script.
var seam: String = EventSheets.save_state_code([
	{"name": "_wallet", "type": "Dictionary"}, {"name": "level", "type": "int"}])

# Or let it choose: scan a script's plain-data fields (skipping node/resource references)
# and generate for the recommended ones in one call.
var ready_to_paste: String = EventSheets.add_save_support("res://addons/my_pack/hoard.gd")

# Inspect what a scan found, to build your own picker (each is {name, type, recommended}).
for field: Dictionary in EventSheets.persistable_fields("res://addons/my_pack/hoard.gd"):
	print(field["name"], " ", field["type"], " keep=", field["recommended"])

# Does something already persist? Works on a path, a Script, or a live Node.
if EventSheets.has_save_support($Enemy):
	pass

# Show what a save will look like on disk BEFORE committing to a format.
var preview: String = EventSheets.preview_save({"level": 5, "pos": Vector2(3, 4)}, "json")

# Enumerate the bundled packs that already ship the seam.
for pack_gd: String in EventSheets.save_capable_scripts():
	print(pack_gd)
```

`save_state_code` follows the repo convention exactly (int/float/bool/String/Dictionary/Array coercion, anything else passes through), and the generated pair is valid GDScript that round-trips a live node. `preview_save` runs the REAL Save System backend for the given format (`"config"`, `"json"`, `"binary"`, `"csv"`, `"ini"`, `"xml"`), so the text you show is byte-for-byte what ships - all six formats preserve exact types. When `eventsheet_addons/save_system/` is not installed, `preview_save` returns an explanatory line and `save_capable_scripts` returns empty rather than erroring.

## 6d. Manual, Reading and Snippet Services

The calls below sit beside the ones above. Each is a plain static on `EventSheets`, and its shape is frozen like the rest. Where a call needs the editor open it says what it returns when there is none.

**Opening the Manual and the guides**

| Method | What it does |
|---|---|
| `open_docs(doc_id := "", anchor := "") -> bool` | Opens the Manual on one page. The one door: Menu, F1, "What does this do?" and any extension come through it. Ids: `""` the index, `ace:<provider_id>/<ace_id>` one verb, `section:<header text>` a picker category, `addon:<pack directory>` a pack's guide, `guide:<page id>` a shipped guide, `module:<module name>` a vocabulary module. An id that names nothing returns false and warns, never a blank page. A guide the bundle leaves out opens its version-pinned repo page in the browser instead |
| `search_docs(query, limit := 25) -> Array[Dictionary]` | Searches the shipped guides plus every pack and project guide found on disk. Each result is `{doc_id, page_id, title, heading, anchor, score}`, best first, and `doc_id` and `anchor` feed straight back into `open_docs`. An empty query lists every page |
| `user_docs_dir() -> String` | Where this project keeps its own Markdown guides (the `eventsheets/project/docs_dir` setting). Every `.md` there joins the Manual's tree under "This project" |
| `docs_version() -> String` | The version every doc link is pinned to, the same constant a release bumps |
| `doc_url(relative_path, anchor := "") -> String` | The absolute, version-pinned URL of a repo-relative guide path. An absolute http(s) URL comes back unchanged, so a pack that hosts its guide elsewhere uses the same call. An empty path gives `""` |
| `open_online_doc(relative_path, anchor := "") -> bool` | Opens that URL in the reader's browser. False when the path is empty |
| `focus_sheet() -> bool` | Puts the keyboard focus back on the sheet itself (what Esc in the Manual means). False when no workspace is open |
| `pulse_control(control_label) -> bool` | Makes the toolbar control with that exact label pulse, so a step that says "click Add Action" points at the button. False when the workspace is closed or has no such control |

**Finding a pack's or a module's guide**

| Method | What it does |
|---|---|
| `addon_guide_name(pack_dir) -> String` | The guide file name (no extension) for a pack directory: its override when it has one, else the Title-Case-Words spelling of the directory |
| `addon_guide_target(pack_dir, help_url := "") -> String` | Where that pack's documentation lives: the pack's own `@ace_help` value when it set one, else the derived repo path. Pure: the caller supplies the help value |
| `addon_guide_for_pack(pack_dir) -> String` | The same answer for a pack directory, reading the pack's own `@ace_help` for you. This is what an `addon:<pack>` id resolves through |
| `addon_guide_for_provider(provider_id) -> String` | The same for a verb's provider. `""` for built-in vocabulary and project-local providers, which have no pack guide |
| `addon_pack_directory(provider_id) -> String` | The pack directory a provider id belongs to (`"PricedTableBehavior"` gives `"priced_table"`). `""` for a built-in or project-local provider |
| `pack_providers(pack_dir) -> PackedStringArray` | Every provider id a pack directory declares, sorted. The inverse of `addon_pack_directory` |
| `open_addon_guide(provider_id) -> bool` | Opens a pack's guide in the browser. False when the provider has none, so a caller can hide the button |
| `module_guide_name(module_or_category) -> String` | The guide file name for a built-in vocabulary unit: a module file, a path or a picker category |
| `module_guide_target(module_or_category) -> String` | Where a built-in unit's documentation lives, as a repo-relative path. `""` when it resolves to nothing. Pure |
| `module_guide_unit(module_or_category) -> String` | The lookup key for a unit: path decoration and the `_aces` suffix dropped, words folded to lowercase and joined by `_`, so `text_fit_aces.gd` and `Text Fit` key the same guide |
| `module_guide_units() -> PackedStringArray` | Every built-in vocabulary module on disk, as lookup units, sorted. The list a test walks to catch a unit whose guide is missing |
| `add_behaviour_from_library(pack_dir) -> bool` | Opens the Behaviour library window on a pack that waits in the library, where Add to project copies it in. False when no editor is open or the library does not carry that pack |

**Reading what a project and its sheets use**

| Method | What it does |
|---|---|
| `all_verbs() -> Array[ACEDefinition]` | Every verb the live registry offers, as immutable definitions (the Manual's reference pages are built from exactly this). Empty when no dock is open |
| `provider_verbs(provider_id) -> Array[ACEDefinition]` | The same, for one provider. Treat the definitions as read-only: they are cached and shared across tabs |
| `project_uses_of(definition) -> Array[Dictionary]` | Where the whole project already uses a verb, as `{sheet, count, rows}`. Worked out fresh each call and stored nowhere. Empty outside the editor |
| `reveal_verb_row(provider_id, ace_id, index := 0) -> bool` | Selects and scrolls to the index-th row of the open sheet that uses a verb, unfolding any group it hides in. False when there is no sheet, no such row, or the index is past the end |
| `reveal_project_row(sheet_path, line) -> bool` | Opens the sheet a project-wide result names and lands on the event at that line, the way a Find result does. False when no workspace is open |
| `values_for_hint(sheet, hint) -> Array[Dictionary]` | Every value the sheet's rows hold in a parameter of one hint, in sheet order, as `{value, param, provider_id, ace_id, event}`. "Which animations does this sheet play" and "which groups does it name" are the same question asked of a different hint, and a pack's own hint gets the same answer as a built-in one |
| `distinct_values_for_hint(sheet, hint) -> PackedStringArray` | The same values with duplicates folded, first mention first |
| `save_keys_used(source) -> Dictionary` | What one script's source says about save keys: `{saved, slot_keys, loaded, remembered}`, each a sorted `PackedStringArray`. The Doctor's own save-key rule, so a save browser or a pack's check reads the same keys the built-in check does. A computed key is reported by neither side |
| `migration_report(read_every_script := false) -> Array[Dictionary]` | Every row the migration has something to say about, as `{sheet, row, from_id, to_id, before, after, asks}`. Sorted and deterministic, writes nothing. The default reads every stored sheet and a capped sample of scripts; pass true for a whole read before a release |
| `round_trip_failure(source) -> String` | The byte gate's reason: `""` exactly when `round_trips(source)` is true, else `"import failed"`, `"compile failed: <errors>"` or `"output differs"` |
| `report_runtime_error(message, script_path, line := 0) -> Dictionary` | Says a runtime error from a running game in the sheet's words (event, row, what the row was trying to do) on the strip and in Output. Returns `{sentence, translated, said, why, explain, original}`, or an empty Dictionary when no dock is open |

**Building and inserting rows**

| Method | What it does |
|---|---|
| `insert_snippet(text, label := "Insert Snippet", as_example := false) -> bool` | Inserts snippet text (the form the editor's Copy produces) below the selection as one undo step, creating any variables it needs. False when no sheet is open or the text is not a snippet. Never hold a row reference across it |
| `timeline(steps := []) -> TimelineRow` | Builds a Timeline block from `[[at_seconds, gdscript_line], ...]` pairs. Steps sort by time; a malformed pair returns null |
| `moment_block(moment_name, steps := []) -> MomentBlockRow` | Builds a moment block, a beat of feedback written as rows that compiles to one coroutine on the host. Each step is `[timing, seconds, code...]` with the timing word `at`, `then`, `hold` or `loop_back`. Returns null on a malformed entry |
| `table_from_file(path, separator := ",") -> Array` | Reads a `.csv` (first line is the column names) as an Array of Dictionaries, one per row, reachable by column name. A missing or unreadable file reads as no rows |
| `table_from_text(text, separator := ",") -> Array` | The same parse over text you already hold. Returns `[]` when the text is empty |
| `register_inspector_look(path) -> bool` | Adds one Inspector look kept outside the two folders the editor reads: a script that extends `EventSheetInspectorLook`. Its name is its file name, and a look of the same name in the project's looks folder still wins. False and nothing added when the file is missing, is not `.gd`, or does not read as a look |
| `use_script_in_sheets(script_path) -> bool` | Tells every sheet in the project to read this script of yours, with no further step. False when the script is already in use, is not a script of the project, or ships with the plugin |

## 7. Full Reference

| Group | Method | Returns | Needs dock? |
|-------|--------|---------|-------------|
| Vocabulary | `register_provider_script(script_path: String)` | `bool` | no (bridges when closed) |
| Vocabulary | `add_provider_to_sheet(script_path: String)` - the one-sheet version: records the script in the open sheet as one undo step | `bool` | yes |
| Vocabulary | `register_block_kind(kind: EventSheetBlockKind)` | `void` | no |
| Vocabulary | `try_register_block_kind(kind: EventSheetBlockKind)` - the same registration, answering `""` when it worked and the plain reason when it did not (no id, a built-in's id, an id already taken) | `String` | no |
| Vocabulary | `unregister_block_kind(kind_id: String)` - takes a kind back; a built-in kind stays. Rows of it already in a sheet show as a missing kind until it is registered again | `bool` | no |
| Vocabulary | `simple_block_kind(config: Dictionary)` | `EventSheetBlockKind` | no |
| Vocabulary | `find_ace(provider_id: String, ace_id: String)` | `ACEDefinition` | yes |
| Vocabulary | `class_vocabulary(target_class: String)` | `Array[ACEDefinition]` | no |
| Editor | `current_sheet()` | `EventSheetResource` | yes |
| Editor | `open_sheet(path: String)` - opens the sheet, or brings its tab forward when that file is already open; false when there is no file at the path | `bool` | yes |
| Editor | `edit(label: String, mutation: Callable)` | `bool` (changed) | yes |
| Editor | `set_status(text: String, is_error := false)` | `void` | yes |
| Editor | `refresh()` | `void` | yes |
| Editor | `register_palette_command(title: String, action: Callable, category := "")` - an optional `category` prefixes the display title ("My Pack: Reroll Loot") so a pack's commands group together in the palette's filter | `void` | no (shows when open) |
| Editor | `unregister_palette_command(title: String, category: String = "")` - pass the category you registered it with, if any | `void` | no |
| Editor | `palette_commands()` | `Array[Dictionary]` | no |
| Editor | `build_inspector_preview(name, type_name, default_text, attributes, exported := true, constant := false)` | `Control` | no |
| Editor | `describe_inspector(type_name, attributes, exported := true, constant := false)` | `String` | no |
| Editor | `completions_for(sheet, field_kind, prefix := "")` - THE names a field of that kind can hold, ranked best first as `{text, detail, kind}`. `field_kind` is the parameter's own `hint` (plus `function_name` / `class_name` / `file`, and a `:argument` suffix where one is needed) | `Array[Dictionary]` | no |
| Editor | `register_completion_source(field_kind: String, source: Callable)` - answer a field kind of your own; `source(sheet, field_kind) -> Array` is asked once per sheet and cached | `void` | no |
| Editor | `unregister_completion_source(field_kind: String)` | `void` | no |
| Editor | `attach_completions(field: LineEdit, field_kind: String)` - ride the one completion popup on your own dialog's field (Tab or Enter accepts, Escape keeps what was typed) | `EventSheetCompletionPopup` | no |
| Rows | `build_condition_action_row(condition_text, action_lines, indent := 0, source := null)` - the primitive for mapping any construct onto the event model | `EventRowData` | yes |
| Rows | `add_field_cell(row, label, text, metadata := {})` - a named slot as a condition-style cell (label leads it, text says what it holds); a published function's parameters use this exact call | `EventRowData` | yes |
| Rows | `build_caption_row(text, indent := 0, row_uid := "", accent := Color(0,0,0,0))` - a wrapping line of prose welded above the row it describes | `EventRowData` | yes |
| Rows | `mark_language_block(row)` - marks a row as GDScript structure (a quiet accent wash) | `EventRowData` | no |
| Rows | `collection_decl(variable_name, entries, dictionary := true)` - a structured multi-line collection declaration (`var waves := { ... }`), the row an opened `.gd`'s canonical literal lifts into. `entries` is `[key, value]` pairs for a dictionary (keys carry their own quotes) or plain values for an array. Append it to an `EventRow`'s actions, or to `sheet.events` for a file-scope table; entries stay individually editable rows. Returns `null` when the name is not an identifier or an entry is refused | `CollectionDeclRow` | no |
| Codegen | `new_sheet(config: Dictionary = {})` | `EventSheetResource` | no |
| Codegen | `compile(sheet: EventSheetResource, output_path := "")` - compiles AND WRITES the script: to `output_path`, else to the sheet's own file after the Save's backup, else (a sheet with no file) nowhere, with a warning in the result; a script that is not this sheet's own is never written over, and `"success"` is `false` with one sentence in `"errors"` | `Dictionary` | no |
| Codegen | `echo(sheet: EventSheetResource)` - what the sheet compiles to, the same result as `compile()`, written NOWHERE | `Dictionary` | no |
| Codegen | `compile_result(sheet: EventSheetResource, output_path := "")` / `echo_result(sheet: EventSheetResource)` - the same two calls answered as an `EventSheetCompileResult` (`success`, `output`, `errors`, `warnings`, `source_map`, `refused_path`) instead of a Dictionary, so the editor completes the names and a typo fails when the script is parsed. `compile()` and `echo()` are unchanged | `EventSheetCompileResult` | no |
| Codegen | `variable_code(variable: LocalVariable)` - ALL the GDScript a variable compiles to, decor comments and Inspector grouping included. For the one line out of it that declares, ask `row_code_line()` | `String` | no |
| Codegen | `row_code_line(row: Resource, sheet := null)` - THE line of the emitted file a row stands for, and what the sheet echoes at its right edge: a `LocalVariable`'s declaration (not the doc comment, the `@export_group` header or a Static local's marker written above it), a `CustomBlockRow`'s last emitted line, an `EventGroup`'s `# @ace_group(...)` line (pass `sheet` - a group's line names its parent). `""` for every other row: those three are the rows the sheet draws an echo on | `String` | no |
| Codegen | `group_declaration_lines(sheet)` - the `# @ace_group(...)` line the compiler writes for each of the sheet's event groups, keyed by the `EventGroup` (uid, name, parent, description, colour and the two flags). What a group head echoes, and what the importer reads back | `Dictionary` | no |
| Rows | `values_for_hint(sheet, hint)` / `distinct_values_for_hint(sheet, hint)` - every value the sheet's rows hold in a parameter of one hint, in sheet order; the second folds duplicates (section 6d) | `Array[Dictionary]` / `PackedStringArray` | no |
| Rows | `insert_snippet(text, label := "Insert Snippet", as_example := false)` - inserts snippet text below the selection as one undo step (section 6d) | `bool` | yes |
| Rows | `timeline(steps := [])` / `moment_block(moment_name, steps := [])` - build a Timeline block or a moment block from plain step lists (section 6d) | `TimelineRow` / `MomentBlockRow` | no |
| Rows | `table_from_file(path, separator := ",")` / `table_from_text(text, separator := ",")` - a CSV as an Array of Dictionaries, one per row (section 6d) | `Array` | no |
| Rows | `sheet_variables(sheet)` - every variable the sheet can name and who owns each, in reading order (this object's, then the globals it reaches for, then the locals in scope). Entries carry `name`, `type_name`, `type_word`, `value`, `scope`, `owner`, `group`, `inspector`, `description`, `insert_text`, `resource`, `autoload` | `Array[Dictionary]` | no |
| Rows | `variable_owner(variables, variable_name)` - the object column a row naming that variable reads with (the sheet's object, an autoload, or `System` for a local), `""` when the sheet declares no such variable. Takes the list `sheet_variables()` returned | `String` | no |
| Rows | `variable_sentence(entry)` - one entry of `sheet_variables()` written the way its row reads it, minus the owner (`Instance whole number hp = 100`) | `String` | no |
| Codegen | `comparison_glyph(operator)` - the glyph a ROW shows for an operator (`<=` reads ≤, `==` reads a single `=`); anything that is not one of the six comes back unchanged | `String` | no |
| Codegen | `opposite_operator(operator)` - the operator that is true exactly when this one is false (`<=` ↔ `>`), or `""` when the text is not one of the six | `String` | no |
| Codegen | `open_gd_as_sheet(source: String)` | `EventSheetResource` | no |
| Codegen | `round_trips(source: String)` | `bool` | no |
| Codegen | `round_trip_failure(source: String)` - the byte gate's reason: `""` when `round_trips` is true, else `"import failed"`, `"compile failed: ..."` or `"output differs"` | `String` | no |
| Codegen | `networking_coverage(sheet)` - how much of what a sheet says about the network arrived as rows: `{read, blocked, total, percent}`, where `total` counts the lines that mention Godot's high-level multiplayer at all and `blocked` is how many of those the canvas can only show as a script block. A pack that adds its own networking reports the same number about the same sheet | `Dictionary` | no |
| Rows | `synced_properties(sheet)` - every property of the sheet's own object that a `MultiplayerSynchronizer` in its scene keeps in step, one entry per property: `name`, `property_path`, `mode` ("always" / "on change" / "at spawn"), `synchronizer`, `synchronizer_path`, `scene_path`, `node_path`, `interval`, `public_visibility`. Read-only and derived on every ask - nothing about replication is stored in the sheet, so a `.gd` still round-trips byte for byte | `Array[Dictionary]` | no |
| Rows | `spawners_of(sheet)` - every `MultiplayerSpawner` this sheet is about: the ones in its own scene and the ones elsewhere whose list can make its scene, told apart by `relation` ("in_scene" / "spawns_this"). Entries carry `name`, `node_path`, `scene_path`, `spawn_path`, `spawn_limit`, `spawn_function`, `scenes`; `spawn_function` is read from the scene's GDScript, because Godot never stores a Callable in a `.tscn` | `Array[Dictionary]` | no |
| Rows | `scene_lights(sheet)` - every light in the scene (or scenes) that run this sheet's script, in scene order. Entries carry `name`, `path`, `class`, `kind` (the plain word - point / directional / omni / spot), `shadows`, `masks` and `shadow_masks` (the raw cull-mask text the scene file holds, `""` meaning the engine default - which is layer 1 for the two 2D masks and EVERY layer for a 3D light's `light_cull_mask`, so read an absent one with the default for that light's dimension), `reference` (the spelling a row addresses it by - `$Torch`, `$Props/Lantern`, `self`), `scene_path` and `properties`. The list the picker's "Lights in this scene" shelf and the head's `lit by` bands are built from. Read-only and derived on every ask, like `synced_properties`: nothing about the scene is stored in the sheet, so a `.gd` still round-trips byte for byte, and the Array you are handed is your own to sort or filter | `Array[Dictionary]` | no |
| Rows | `sheet_messages(sheet)` - every function the sheet publishes as a MESSAGE (the ones carrying an `@rpc`, which is what makes a call travel), in declaration order: `name`, `params`, `annotation` verbatim, `words` (that annotation read back in the sheet's own words, "from anyone · also here · reliable") and `note`, the amber line an option Godot does not take earns. This is the list a Send row picks from, so a pack building its own send surface offers exactly what the shipped one offers | `Array[Dictionary]` | no |
| Codegen | `message_annotation(original: String, answers: Dictionary)` - the `@rpc(...)` line a set of answers writes, given whatever the file already had. Answers are keyed by the `EventSheetMessageFacts.FIELD_*` words plus `channel`; a set that still MEANS what `original` said hands `original` back verbatim, so a pack editing a message through this cannot rewrite a `.gd` it did not change | `String` | no |
| Rows | `sheet_visibility_filters(sheet)` - every function of the sheet a `MultiplayerSynchronizer` asks whether a player may see its node, `{name, synchronizer}` in the order the rows name them (`synchronizer` is `""` when the asking row acts on the sheet's own node). Derived like `sheet_messages`: being a filter is the row that hands the function over, not a flag on the function | `Array[Dictionary]` | no |
| Codegen | `networking_coverage_text(sheet)` - the same count in the words the sheet shows ("every networking line reads as a row - 9 of 9"), translated through the editor language; `""` when the sheet says nothing about the network | `String` | no |
| Codegen | `publish_pack(sheet, base_path, icon_path := "")` - the whole pack pipeline (icon detect, de-coding lifts, stable uids, banner-less compile); shared by the bundled builders and Export Addon | `Dictionary` | no |
| Codegen | `stabilize_row_uids(sheet)` - deterministic row uids so regeneration is byte-stable | `void` | no |
| Codegen | `resource_grid(columns, options := {})` - the Inspector-grid descriptor from plain column phrases (`"kind: coin\|gem\|key"` = a dropdown column; a choice written `key=Label` shows the label and stores the key) | `Dictionary` | no |
| Codegen | `attach_validator(sheet, variable_name)` - creates validate_<variable>() and wires the live-warning attribute | `String` | no |
| Save | `save_state_code(fields: Array)` | `String` | no |
| Save | `persistable_fields(script_path: String)` | `Array[Dictionary]` | no |
| Save | `has_save_support(target)` (path / Script / Node) | `bool` | no |
| Save | `add_save_support(script_path: String)` | `String` | no |
| Save | `save_capable_scripts()` | `PackedStringArray` | no |
| Save | `preview_save(data: Dictionary, format: String, key := "state")` | `String` | no |
| Health | `doctor()` | `Dictionary` | no |
| Health | `project_scripts()` - the audit's own list of the project's scripts, the one to scan when a failure lives in emitted code (section 6) | `PackedStringArray` | no |
| Health | `migration_report(read_every_script := false)` - every row the migration has something to say about, writes nothing (section 6d) | `Array[Dictionary]` | no |
| Health | `save_keys_used(source)` - the save keys one script's source reads and writes, by the Doctor's own rule (section 6d) | `Dictionary` | no |
| Health | `report_runtime_error(message, script_path, line := 0)` - says a runtime error in the sheet's words (section 6d) | `Dictionary` | yes |
| Health | `register_doctor_check(check_id: String, check: Callable)` | `void` | no |
| Health | `unregister_doctor_check(check_id: String)` | `void` | no |
| Health | `scenes_using_resource(resource_path: String, own_scene := "")` - every OTHER scene of the project that loads this file, from ONE indexed scan shared by everything that asks and dropped whole on the editor's filesystem signal. The first ask blocks until the scan finishes; every ask after it is a table lookup | `PackedStringArray` | no |
| Health | `scripts_calling(function_name: String, own_script := "")` - every project script that calls a function of this name, off the same one scan. Matched BY NAME, so show it as a list to check rather than to act on | `PackedStringArray` | no |
| Seams | `register_row_menu_item(label, filter, action)` / `unregister_row_menu_item(label)` / `row_menu_items_for(resource)` | `void` / `Array[Dictionary]` | no (shows when open) |
| Seams | `register_simple_ace(config: Dictionary)` / `unregister_simple_ace(id, provider_id := "Extension")` / `simple_ace(config)` / `simple_aces()` | `ACEDefinition` / `Array[ACEDefinition]` | no (joins next refresh) |
| Seams | `param_spec(config: Dictionary)` - normalizes one param/field config: `default` and `default_value` are interchangeable, `options` takes a plain list / a `{value: label}` dictionary / ready-made pairs, and `hint: "comparison"` expands to the whole labeled operator dropdown seeded to `==`. `simple_ace()` and `simple_block_kind()` run every param through it | `Dictionary` | no |
| Seams | `combo_options(source)` / `comparison_options(equal_token := "==")` - dropdown options as `{key, label}` pairs, so a row READS as English while INSERTING the real token. Pass `equal_token` when your runtime stores a single `=` | `Array` | no |
| Seams | `curate_provider(script_path, edits)` - writes `# @ace_*` annotations into a script you own (label, category, kind, opt-out, param specs). Only `##` comments are added or removed - never a signature or body - the file is backed up first, and re-applying the same edits is a no-op | `Dictionary` | no |
| Seams | `keep_old_verb_working(script_path, old_member, new_member, message := "")` - appends a deprecated forwarding shim so a RENAMED member keeps working for the sheets that already use it. Purely additive (no signature, body or call site is edited), backed up first, and the shim carries `@ace_deprecated` so the old name is hidden from the picker while still resolving | `Dictionary` | no |
| Seams | `publish_pack_version(script_path, bump, note)` - the Sheet > Publish New Version ritual, callable from tooling: bumps `@ace_version` semver-style (`"patch"` / `"minor"` / `"major"`; a missing version reads as 1.0.0 first), records the note as a `## X.Y.Z: note` doc comment directly under the annotation, backs the script up first. Returns `{ok, old_version, new_version}` | `Dictionary` | no |
| Seams | `addon_guide_skeleton(script_path)` - the docs/Addons guide template pre-filled from the pack's REAL vocabulary: title, numbered TOC, a reference table per kind, Inspector properties with their defaults, how to read the pack from an expression, and the house-standard use-case scaffolding (15 numbered blanks + 5 "Other use cases" prompts). Returns the Markdown text; `tools/scaffold_addon_guide.gd` is the CLI wrapper | `String` | no |
| Vocabulary | `project_classes()` - the `Node`-derived classes and autoloads THIS project declares, as `{name, path, kind, autoload}` entries. The input set behind the picker's Your Project section; data classes and helpers are excluded because nobody picks an action on them | `Array` | no |
| Vocabulary | `override_verb(provider_id, ace_id, edits)` - refines how a REFLECTED member presents: `{"display_name": …}`, `{"category": …}`, `{"hidden": true}`; a null or empty value clears that facet. Stored in the project's override catalog, never in the user's script. Presentation only - ids and emitted calls never change, so deleting the catalog restores the inferred vocabulary and leaves every compiled sheet byte-identical. A member whose identity comes from `@ace_*` annotations is unaffected: source outranks the catalog | `void` | no |
| Vocabulary | `exclude_class(class_id, excluded := true)` - hides (or restores) a whole reflected class: its card and everything it publishes | `void` | no |
| Vocabulary | `bake_overrides(script_path, class_id)` - writes that class's catalog overrides INTO its script as `# @ace_*` comments (backed up first, comment lines only, no signature or body touched, idempotent), then drops the ones it actually wrote from the catalog. Returns `curate_provider`'s result plus `baked`: how many were written. Members the writer could not find are reported in `skipped` and their overrides are KEPT | `Dictionary` | no |
| Seams | `register_param_editor(tag: String, factory: Callable)` / `param_editor_for(tag)` | `void` / `Callable` | no |
| Seams | `register_param_help(hint: String, paragraph: String)` / `param_help_for(hint)` - what the tooltip of a field carrying that hint says in the parameters window, under the parameter's own description. A registration overrides the builtin wording; one paragraph per hint, last registration wins | `void` / `String` | no |
| Seams | `register_param_commit_validator(hint, validator)` / `param_commit_validator_for(hint)` - `validator(value) -> Dictionary` runs when the params dialog COMMITS a field with that hint; return `{}` to pass, or `{title, message, confirm_text, cancel_text, on_confirm}` to ask first (the dialog delivers the commit exactly once however the prompt closes) | `void` / `Callable` | no |
| Seams | `on_sheet_opened(callback)` / `on_sheet_saved(callback)` / `on_sheet_compiled(callback)` / `off_sheet_opened(callback)` / `off_sheet_saved(callback)` / `off_sheet_compiled(callback)` - the same Callable takes a listener back | `void` | no |
| Seams | `register_starter({label, build})` / `unregister_starter(label)` / `registered_starters()` | `void` / `Array[Dictionary]` | no |
| Seams | `register_quick_add_synonyms(map: Dictionary)` / `unregister_quick_add_synonyms(keys: PackedStringArray)` | `void` | no |
| Seams | `register_section_description(name, blurb)` / `unregister_section_description(name)` - a built-in blurb it replaced comes back | `void` | no |
| Seams | `register_preference(builder: Callable)` / `unregister_preference(builder)` / `preference_builders()` | `void` / `Array[Callable]` | no |
| Seams | `register_tour(name, steps)` / `start_tour(steps)` | `void` / `bool` | start needs dock |
| Seams | `register_inspector_look(path)` - adds one Inspector look kept outside the two folders the editor reads (section 6d) | `bool` | no |
| Seams | `use_script_in_sheets(script_path)` - tells every sheet in the project to read this script of yours (section 6d) | `bool` | no |
| Seams | `register_editor_preview(script_path, sampler)` / `editor_preview_sampler_for(script_path)` (kept, do nothing: behaviours preview with their own Preview button) | `void` / `Callable` | no |
| Seams | `register_editor_gizmo(script_path, drawer)` / `unregister_editor_gizmo(script_path)` / `editor_gizmo_drawer_for(script_path)` | `void` / `Callable` | no |
| Seams | `register_card_schema(name, provider)` / `unregister_card_schema(name)` / `card_schema(name)` - the vocabulary behind a card-list Inspector drawer (`eventsheet:cards:kind=<k>,schema=<n>,stripes=<k>` on an Array of Dictionaries). `provider()` returns `{kinds: [{kind, category, label, help, fields, live, defaults, badge, actions}], label_key, enabled_key, stripes}`; a field's `drawer` word is the same word an export marker uses. A callable rather than a Dictionary because a pack's kinds are known when the Inspector opens, not when the plugin boots. Unregistered reads as `{}`, and such a list still draws and still saves its own bytes | `void` / `void` / `Dictionary` | no |
| Seams | `card_schema_from_aces(aces, fallback_category := "")` - a card schema DERIVED from ACE descriptors: one kind per verb, its label and help from the words the picker reads out, its fields from the verb's own parameters. The whole registration is then one line: `register_card_schema("my_steps", EventSheets.card_schema_from_aces.bind(my_aces))` | `Dictionary` | no |
| Seams | `register_inspector_preview(script_path, renderer)` / `unregister_inspector_preview(script_path)` / `inspector_preview_renderer_for(script_path)` - the picture at the top of an object's Inspector for a script that cannot ship `inspector_preview_texture(size)` itself. `renderer(object, size) -> Texture2D`, and it outranks the method. The object asks for the card with a `# @inspector_preview` comment | `void` / `void` / `Callable` | no |
| Seams | `register_toggle_icon_provider(name, renderer)` / `unregister_toggle_icon_provider(name)` / `toggle_icon_provider_for(name)` - pictures for a toggle-buttons drawer whose marker names this provider (`...:icons=<name>`; a source holding `%s` is a path pattern instead and needs nothing registered). `renderer(option, size) -> Texture2D`, called once per option as the row builds, at edit time only; return null and the button keeps its word | `void` / `void` / `Callable` | no |
| Editor | `add_trigger_for_signal(signal_name, args_signature)` | `bool` | yes |
| Vocabulary | `build_signal_trigger_event(signal_name, args_signature)` / `signals_of(node)` | `EventRow` / `Array[Dictionary]` | no |
| Seams | `register_asset_drop_handler(extensions, build, description := "")` / `unregister_asset_drop_handler(extensions)` (a built-in handler it replaced comes back) - files dropped on the canvas become rows (actions join the hit event; other rows land top-level) | `void` | no (fires when open) |
| Seams | `asset_drop_builder_for(extension)` / `handled_asset_extensions()` | `Callable` / `PackedStringArray` | no |
| Seams | `builtin_action(ace_id, params)` - a picker-identical ACEAction from a built-in descriptor, {uid} baked | `ACEAction` | no |
| Seams | `preload_block_for(asset_path)` - a preload Custom Block row with a safe constant name | `CustomBlockRow` | no |
| Seams | `preview_behaviors()` | `bool` | yes |
| Seams | `verify_pack(pack_gd_path: String)` | `Dictionary` | no |
| Seams | `pack_shipped_assets(pack_script_path: String)` - what a pack brings besides its script, as `{shader, scene}` (each `""` when it ships none). DERIVED from the pack's own folder: the one `.gdshader` beside the script is its shader and the one `.tscn` is the scene adding it drops in, so an asset ships by being in the folder with nothing to declare | `Dictionary` | no |
| Seams | `install_pack_effect(shipped_shader: String, into_folder := "res://effects")` - copies that shader into the author's project and makes sure a material wears it, answering `{ok, shader_path, material_path, created}`. Nothing is ever overwritten, so a second node added later finds the author's edited copy and uses it, and `created` names only what this call really wrote | `Dictionary` | no |
| Localisation | `translate(text: String)` | `String` | no |
| Localisation | `register_translation_file(path: String)` | `bool` | no |
| Localisation | `available_languages()` | `PackedStringArray` | no |
| Localisation | `set_editor_language(locale: String)` - a language code is remembered for this user; an empty string forgets it and follows Godot's editor language again | `void` | no |
| Manual | `open_docs(doc_id := "", anchor := "")` / `search_docs(query, limit := 25)` / `user_docs_dir()` / `docs_version()` / `doc_url(relative_path, anchor := "")` / `open_online_doc(relative_path, anchor := "")` / `focus_sheet()` / `pulse_control(control_label)` - the Manual's own doors, kept for compatibility; each is described in section 6d | various | some need the dock |
| Manual | `addon_guide_name(pack_dir)` / `addon_guide_target(pack_dir, help_url := "")` / `addon_guide_for_pack(pack_dir)` / `addon_guide_for_provider(provider_id)` / `addon_pack_directory(provider_id)` / `pack_providers(pack_dir)` / `open_addon_guide(provider_id)` / `add_behaviour_from_library(pack_dir)` - where a pack's guide lives, kept for compatibility (section 6d) | `String` / `PackedStringArray` / `bool` | some need the dock |
| Manual | `module_guide_name(unit)` / `module_guide_target(unit)` / `module_guide_unit(unit)` / `module_guide_units()` - where a built-in vocabulary unit's guide lives, kept for compatibility (section 6d) | `String` / `PackedStringArray` | no |
| Manual | `all_verbs()` / `provider_verbs(provider_id)` / `project_uses_of(definition)` / `reveal_verb_row(provider_id, ace_id, index := 0)` / `reveal_project_row(sheet_path, line)` - what the Manual's reference pages read, kept for compatibility (section 6d) | `Array` / `bool` | yes |

`compile_result()` and `echo_result()` carry the same facts as variables of an `EventSheetCompileResult`: `result.output`, `result.success`, `result.errors` and `result.warnings` (both `PackedStringArray`), `result.source_map` and `result.refused_path`. Reach for them in new code; the Dictionary calls stay for every script that already reads their keys.

`compile()`'s and `echo()`'s Dictionary keys: `"output"` (the source text: this key, not "source"), `"success"`, `"errors"`, `"warnings"`, `"source_map"`. `doctor()`'s: `"findings"` (each `{severity, check, path, message}`), `"errors"`, `"warnings"`, `"infos"`.

## 8. Use Cases

Brief sketches - each is one real pattern, ready to adapt.

### 1. A palette command that stamps a session header

**Scenario:** every work session starts with a dated comment at the top of the sheet.

```gdscript
EventSheets.register_palette_command("Add Session Header", func() -> void:
	EventSheets.edit("Add Session Header", func(sheet: EventSheetResource) -> void:
		var comment: CommentRow = CommentRow.new()
		comment.text = "Session: %s" % Time.get_date_string_from_system()
		sheet.events.insert(0, comment)))
```

### 2. A CI script that health-checks the whole project

**Scenario:** the build server fails a merge when any sheet drifted from its generated script.

```gdscript
# headless: godot --headless --path . --script ci_check.gd
var report: Dictionary = EventSheets.doctor()
quit(1 if int(report.get("errors", 0)) > 0 else 0)
```

### 3. Byte-gating your pack's emission in its own tests

**Scenario:** your custom block kind changes its emit(); the pack's test proves no user file can ever corrupt.

```gdscript
ok = _check("my block round-trips", EventSheets.round_trips(fixture_source), true) and ok
```

### 4. A Doctor check that ships with your pack

**Scenario:** your dialogue pack knows a broken setup when it sees one - and says so in every Doctor runner.

```gdscript
EventSheets.register_doctor_check("dialogue.missing_files", func(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	for sheet_path: String in sheet_paths:
		if _references_missing_dialogue(sheet_path):
			findings.append({"severity": "warning", "check": "dialogue.missing_files", "path": sheet_path, "message": "References a .dialogue file that does not exist."}))
```

### 5. Registering your plugin's vocabulary on load

**Scenario:** your editor plugin adds vocabulary to every project it is installed in - no files copied.

```gdscript
func _enter_tree() -> void:
	EventSheets.register_provider_script("res://addons/my_plugin/my_verbs.gd")
```

### 6. A one-shot codemod over the open sheet

**Scenario:** an audio rebalance halves every Play Sound volume in the sheet - one undo step.

```gdscript
EventSheets.edit("Halve Sound Volumes", func(sheet: EventSheetResource) -> bool:
	var changed: bool = false
	for row: Resource in sheet.events:
		changed = _halve_volumes_in(row) or changed
	return changed)
```

### 7. A tool UI built from reflected vocabulary

**Scenario:** your custom dock lists everything a selected node class can do, using the same definitions the picker shows.

```gdscript
for definition: ACEDefinition in EventSheets.class_vocabulary("CharacterBody2D"):
	list.add_item("%s  (%s)" % [definition.display_name, definition.category])
```

### 8. Jump-open a sheet from your own panel

**Scenario:** your quest tool deep-links from a quest entry to the sheet that implements it.

```gdscript
if EventSheets.open_sheet("res://quests/rescue_quest.gd"):
	EventSheets.set_status("Opened the Rescue quest sheet.")
```

### 9. A jam-day "strip the debug residue" cleanup command

**Scenario:** it is the last hour of a game jam and print statements are scattered across the sheet; one palette command deletes every debug Print row so the build ships clean.

```gdscript
EventSheets.register_palette_command("Strip Debug Prints", func() -> void:
	var removed: bool = EventSheets.edit("Strip Debug Prints", func(sheet: EventSheetResource) -> bool:
		var before: int = sheet.events.size()
		sheet.events = sheet.events.filter(func(row: Resource) -> bool: return not _is_debug_print(row))
		return sheet.events.size() != before)
	EventSheets.set_status("Debug prints removed." if removed else "No debug prints found."))
```

### 10. A team style pin in CI so emission never drifts

**Scenario:** your team standardises on one weapon pack; a CI test compiles a canonical sheet and pins the exact output string, so an accidental template edit fails the merge before it reaches anyone.

```gdscript
var result: Dictionary = EventSheets.echo(_canonical_weapon_sheet())
ok = _check("weapon emission is frozen", result["output"], _golden_weapon_source) and ok
```

### 11. An Inspector preview inside your pack's setup dialog

**Scenario:** your loot pack's config dialog lets a designer set a drop-rate variable, and you show the live Inspector mock with its range drawer so they see exactly how the field will look and what it ships as before they commit.

```gdscript
var attrs: Dictionary = {"range": {"min": "0", "max": "1"}, "drawer": "progress_bar", "header": "Loot"}
dialog.add_child(EventSheets.build_inspector_preview("drop_rate", "float", "0.25", attrs))
dialog.hint_label.text = EventSheets.describe_inspector("float", attrs)
```

### 12. A migration codemod that renames a retired action

**Scenario:** you deprecated an old inventory action and shipped a replacement; a one-shot palette command rewrites every affected row across the open sheet in a single undo step, so upgrading a project is one click, not a manual find-and-replace.

```gdscript
EventSheets.edit("Migrate Inventory Verbs", func(sheet: EventSheetResource) -> bool:
	var changed: bool = false
	for row: Resource in sheet.events:
		changed = _rewrite_legacy_inventory_ace(row) or changed
	return changed)
```

A codemod only reaches the sheets someone opens. If you RENAMED a member on a provider script, also leave the old name standing, because renaming changes the `ace_id` and the compiler prefers the template baked onto the row: an untouched sheet still emits the OLD call, compiles clean, and fails at game runtime. One call writes a deprecated forwarding shim of the old name (additive, backed up first, hidden from the picker so nobody adds it to new work):

```gdscript
EventSheets.keep_old_verb_working("res://addons/my_pack/inventory.gd",
	"give_item", "grant_item", "Renamed to grant_item in 2.0.")
```

The Doctor's `orphaned-verb` check is the safety net for the case you miss: it reports an error when a script calls a provider member that no longer exists.

### 13. A pre-merge round-trip sweep over every hand-edited script

**Scenario:** a teammate hand-edited some generated `.gd` files; a headless CI script re-imports each one and asserts it still round-trips, catching any edit that would corrupt on the next open before it lands on main.

```gdscript
# headless: godot --headless --path . --script roundtrip_sweep.gd
for path: String in _all_sheet_scripts():
	var source: String = FileAccess.get_file_as_string(path)
	if not EventSheets.round_trips(source):
		push_error("Round-trip broke: %s" % path)
		quit(1)
```

### 14. Make your behavior animate in the editor (the Preview button)

**Scenario:** your pack ships an oscillating or orbiting motion behavior and you want users to see it move in the editor viewport - press Preview on the behavior in the Inspector, watch it go, and get the node back exactly where it was when the preview stops.

In a pack builder, set `sheet.previews = true`. The compiled script then carries `@tool`, a
Preview / Stop preview button in the Inspector and one guarded line at the top of every
per-frame callback, so the behavior's own code is what plays - there is no second copy of the
motion to keep in step. The host's stored properties are written down when Preview starts and
put back on Stop, on leaving the scene and before every save, so the scene file never changes. Moving the host by hand while it plays (a drag in the viewport, an Inspector edit, an undo) is the one change that is kept: the preview stops and the host stays where you put it. A preview tells that apart from its own writes by the values it last left on the host, noted just before a frame is drawn.
A behavior that waits to be told to start sets `sheet.preview_begin_code`; one that only moves
when something sets it off sets `sheet.preview_nudge_code` for a Nudge button.

`EventSheets.register_editor_preview` and `preview_behaviors` still exist so older code keeps
running, but they do nothing: the older sampler function and the Tools menu item are gone.

**Editor gizmos** are the preview seam's sibling for STATIC setup: instead of animating the
host over time, the behavior draws its configuration in the 2D viewport while its node is
selected - a bounds rectangle, a sight cone, a patrol route. Ship a second pure static:

```gdscript
static func editor_gizmo_draw(params: Dictionary, host: Node2D, canvas: CanvasItem) -> void:
	# params: the behavior node's script variables (exported knobs AND internal state), live.
	# canvas: a transient child of the host - plain draw_* calls paint in HOST-LOCAL space.
	# For world-space shapes, draw through the host's inverse transform first:
	canvas.draw_set_transform_matrix(host.get_global_transform().affine_inverse())
	canvas.draw_rect(params.get("patrol_area", Rect2()), Color.CYAN, false, 2.0)
```

Selecting the host draws every opted-in child behavior; selecting the behavior node draws just
that one. The canvas is an owner-less transient child (never saved into the scene) that
repaints every frame, so Inspector tweaks and host movement track live. The Bound To pack
ships one - select any bound node and the bound rectangle appears, with a dashed inner line
showing where the origin can reach under edge binding. For scripts you cannot edit, register
the drawer externally with `EventSheets.register_editor_gizmo(script_path, drawer)` - same
signature, takes priority over the static.

### 15. Add save support to your pack's node with one call

**Scenario:** your pack ships a behavior that holds runtime state (a stat pool, a cooldown, an owned-items dictionary) and you want it to survive a save. A setup command scans the script and drops the generated `save_state`/`load_state` pair on the clipboard, so wiring persistence in is paste-and-done - the same convention a variable's Save choice writes.

```gdscript
EventSheets.register_palette_command("My Pack: Add Save Support", func() -> void:
	var seam: String = EventSheets.add_save_support("res://addons/my_pack/hoard.gd")
	DisplayServer.clipboard_set(seam)
	EventSheets.set_status("Save-support seam copied - paste it into hoard.gd."))
```

And a Doctor check that flags a pack node holding obvious state but shipping no seam, so a persistence gap surfaces in CI instead of at a player's "why didn't my progress save":

```gdscript
EventSheets.register_doctor_check("my_pack.needs_save_support", func(sheet_paths: PackedStringArray, findings: Array[Dictionary]) -> void:
	var hoard := "res://addons/my_pack/hoard.gd"
	if not EventSheets.persistable_fields(hoard).is_empty() and not EventSheets.has_save_support(hoard):
		findings.append({"severity": "info", "check": "my_pack.needs_save_support",
			"path": hoard, "message": "Holds state but has no save_state/load_state seam."}))
```

### 16. Lint every sheet the moment it is saved

**Scenario:** a team rule says no sheet ships with a `TODO` comment row. Instead of a pre-commit hook nobody installs, the check rides the editor's own save funnel and reports in the status line the instant it happens.

```gdscript
EventSheets.on_sheet_saved(func(payload: Dictionary) -> void:
	var sheet: EventSheetResource = payload.get("sheet")
	var todos: int = 0
	for row: Variant in sheet.events:
		if row is CommentRow and str((row as CommentRow).text).begins_with("TODO"):
			todos += 1
	if todos > 0:
		EventSheets.set_status("%d TODO comment(s) still in %s." % [todos, payload.get("path", "")], true))
```

`on_sheet_opened` and `on_sheet_compiled` carry the same payload shape, so a sync tool or exporter subscribes instead of polling the filesystem.

### 17. Teach the canvas to accept your own asset type

![The rows the built-in drop handlers build: a scene spawn, a sound, a JSON load and a resource preload](images/asset-drop.png)

**Scenario:** your studio authors dialogue as `.dlg` files. Dropping one on a sheet should build the row a writer would have added by hand, not make them go looking through the picker.

```gdscript
EventSheets.register_asset_drop_handler(PackedStringArray(["dlg"]), func(path: String, _target_event: Resource) -> Resource:
	return EventSheets.builtin_action("CallMethod", {
		"target": "DialogueRunner",
		"method": "play",
		"args": "\"%s\"" % path,
	}), "Play a .dlg dialogue file")
```

Return an ACEAction to join the event that was dropped on, any other row resource to land at the top level, or `null` to decline the file.

### 18. A domain-specific editor for one parameter

**Scenario:** your pack's rows take a `wave_id`, and typing it from memory is how typos ship. A custom editor turns that one field into a dropdown backed by your real wave table, while every other field stays a plain box.

```gdscript
EventSheets.register_param_editor("wave_id", func(param: Dictionary, initial_text: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = initial_text
	var pick := Button.new()
	pick.text = "▾"
	pick.pressed.connect(func() -> void: _open_wave_picker(field))
	field.add_child(pick)
	return field)
```

The dialog reads the final value from `.text`, so the control can be as rich as you like as long as it is a `LineEdit` subclass. This customises ACE parameters, not Custom Block schema fields.

Describe it too, or the field's tooltip is generic on the very field that needed explaining:

```gdscript
EventSheets.register_param_help("wave_id",
	"A wave from the campaign table. The list is what Waves.tres declares; picking one writes its id.")
```

The strip shows the parameter's own description first and this paragraph after it, for the focused
field only.

### 18b. A dropdown whose choices explain themselves

**Scenario:** your action takes a movement mode, and `Walk` / `Run` / `Fly` say nothing about what
each one does. An option may carry a `note` - the line that reads under it in the dialog's list.

```gdscript
EventSheets.param_spec({
	"id": "mode", "display_name": "Mode", "type_name": "String", "default_value": "run",
	"options": [
		{"key": "walk", "label": "Walk", "note": "ground speed, no drift"},
		{"key": "run", "label": "Run", "note": "double speed, keeps momentum"},
		{"key": "fly", "label": "Fly", "note": "ignores gravity"},
	],
})
```

`note` is optional per option: one without it renders exactly as it always did. It is display only -
the emitted value is still the `key`.

### 19. Ask before a parameter commits something destructive

**Scenario:** a `save_slot` of `0` wipes the autosave. The value is legal, so it must not be blocked, but nobody should type it by accident.

```gdscript
EventSheets.register_param_commit_validator("save_slot", func(value: String) -> Dictionary:
	if value.strip_edges() != "0":
		return {}
	return {
		"title": "Overwrite the autosave?",
		"message": "Slot 0 is the autosave. Writing to it replaces the player's rolling save.",
		"confirm_text": "Use slot 0",
		"cancel_text": "Pick another slot",
	})
```

Return `{}` to let the commit through. The dialog owns the hard part: the commit is deferred and then delivered exactly once however the prompt closes, so you never get a double-apply or a silent drop.

### 20. A right-click menu item that only appears on your rows

**Scenario:** your pack ships a state-machine row, and the natural gesture is "jump to the state this transitions to". A row-menu item puts it where a user right-clicks, filtered so it never clutters anyone else's rows.

```gdscript
EventSheets.register_row_menu_item("Go to Target State",
	func(res: Resource) -> bool:
		return res is CustomBlockRow and (res as CustomBlockRow).kind_id == "my_pack.transition",
	func(res: Resource) -> void:
		_focus_state(str((res as CustomBlockRow).fields.get("to", ""))))
```

The filter receives the row's source resource, so a block row is matched on its `kind_id` and an ACE row on whatever identifies it.

### 21. Make the quick-add bar speak your team's words

**Scenario:** your designers say "spawn a mob", the vocabulary says "Instantiate Scene". Rather than retraining people, map their words onto the real action.

```gdscript
EventSheets.register_quick_add_synonyms({
	"spawn": "Instantiate Scene",
	"mob": "Instantiate Scene",
	"sfx": "Play Sound",
	"shake": "Screen Shake",
})
```

Typing "spawn a mob" into the quick-add bar now matches the real action, so the team's habitual language stops being a barrier to finding vocabulary.

### 22. A starter template so new sheets begin correct

**Scenario:** every enemy in your project needs the same three rows to behave. A starter puts that skeleton in the **Create New > Event Sheet** dialog, so a new sheet begins right instead of being fixed later.

```gdscript
EventSheets.register_starter({
	"label": "Enemy (my pack)",
	"build": func() -> EventSheetResource:
		var sheet: EventSheetResource = EventSheets.new_sheet({"host_class": "CharacterBody2D"})
		sheet.variables = {"health": {"type": "int", "default": 30, "exported": true}}
		var ready_row := EventRow.new()
		ready_row.trigger_provider_id = "Core"
		ready_row.trigger_id = "OnReady"
		sheet.events.append(ready_row)
		return sheet,
})
```

The Callable runs fresh on every create, so two new sheets never share a resource instance.

### 23. Draw your behaviour's setup in the 2D viewport

![A Bound To behaviour's gizmo drawn over the selected node: the solid bound rectangle and the dashed origin-reach line](images/behavior-gizmo.png)

**Scenario:** a patrol behaviour has a radius nobody can see until the game runs. A gizmo draws it while the node is selected, so tuning happens in the editor.

```gdscript
EventSheets.register_editor_gizmo("res://eventsheet_addons/patrol/patrol.gd",
	func(params: Dictionary, _host: Node2D, canvas: CanvasItem) -> void:
		var radius: float = float(params.get("patrol_radius", 0.0))
		canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.4, 0.8, 1.0, 0.7), 2.0))
```

### 24. Ship your pack's vocabulary in your users' language

**Scenario:** your pack is used by a Japanese studio. Its vocabulary should read in Japanese without forking the pack.

```gdscript
EventSheets.register_translation_file("res://addons/my_pack/i18n/ja.csv")
```

The file follows the editor's own drop-in CSV format (a `keys` column plus one column per locale), and `EventSheets.translate(text)` resolves through it, so the pack follows whatever language the editor is set to.

### 25. An onboarding tour for a new teammate

**Scenario:** a new hire opens the project on day one. A tour walks them through your team's conventions in the editor itself, and each step ticks itself off as they do it.

```gdscript
EventSheets.register_tour("My Studio Onboarding", [
	{"title": "Open the enemy sheet", "body": "Every enemy lives in enemies/. Open one.",
	 "task": "Open any sheet under enemies/",
	 "check": func(sheet: EventSheetResource) -> bool: return sheet != null},
	{"title": "Add a trigger", "body": "Enemies always start from On Ready.",
	 "task": "Add an On Ready event",
	 "check": func(sheet: EventSheetResource) -> bool: return not sheet.events.is_empty()},
])
```

### 26. Give your plugin's setting a home

**Scenario:** your extension has exactly one option, and it does not deserve its own settings dialog.

```gdscript
EventSheets.register_preference(func() -> Control:
	var toggle := CheckBox.new()
	toggle.text = "My Pack: verbose compile log"
	toggle.button_pressed = ProjectSettings.get_setting("my_pack/verbose", false)
	toggle.toggled.connect(func(on: bool) -> void:
		ProjectSettings.set_setting("my_pack/verbose", on)
		ProjectSettings.save())
	return toggle)
```

The row joins the General page of **Tools > Settings**, built fresh each time the window opens.

### 27. One action, no provider file

**Scenario:** you want to add a single action from a tool script or a test, without creating a provider script just to hold it.

```gdscript
EventSheets.register_simple_ace({
	"id": "Dash", "kind": "action",
	"display_name": "Dash Forward", "category": "My Pack",
	"template": "velocity.x = {speed} * 2.0",
	"params": [{"id": "speed", "type_name": "float", "default": "300.0"}],
	"description": "Doubles horizontal speed for a burst.",
})
```

It joins every sheet's picker for the session, so re-register on plugin load. The `id` is a contract the moment a sheet uses it: renaming it breaks saved sheets exactly as renaming an `ace_id` would.

### 28. Ship a shader (or a whole scene) with your pack

**Scenario:** your behavior is a shader effect, so the pack does nothing until a `.gdshader` is in the author's project and a material wearing it is on their node.

You declare none of that. Put the file in the pack's own folder: the one `.gdshader` beside the script is the pack's shader, and the one `.tscn` beside it is the scene that adding the pack drops in instead of a bare node - which is how a pack whose script extends something other than `Node` joins a scene at all.

```gdscript
var shipped: Dictionary = EventSheets.pack_shipped_assets(
	"res://eventsheet_addons/hit_flash/hit_flash_behavior.gd")
# -> {"shader": "res://eventsheet_addons/hit_flash/hit_flash.gdshader", "scene": ""}

var installed: Dictionary = EventSheets.install_pack_effect(str(shipped["shader"]))
# -> {"ok": true, "shader_path": "res://effects/hit_flash.gdshader",
#     "material_path": "res://effects/hit_flash_material.tres", "created": [...]}
```

Adding the pack from the Object bar already does this and dresses the node through the editor's own undo, so Ctrl+Z takes the whole thing back. The two calls are public so your own tooling can do it on its own terms - a setup wizard, or a test installing into `user://`. Nothing is ever overwritten: the copy in `res://effects/` is the author's file from the first add, their edits to it survive every later add, and a node already wearing a `ShaderMaterial` of its own keeps it.

## 9. Testing Your Extension

The plugin's own API test (`tests/eventsheets_api_test.gd`) is a working template: codegen and vocabulary pins run dock-free; editor pins build a real dock (`EventSheetEditor.new()` then `setup(sheet)`) with a fake undo manager. For your extension, the highest-value pins are:

- **Emission stability:** compile a small hand-built sheet using your vocabulary and pin the exact output string.
- **The byte gate:** `EventSheets.round_trips(fixture_source)` for every shape your block kind claims to lift.
- **Palette presence:** after registration, your title appears in `EventSheets.palette_commands()`.
- **Doctor findings:** register your check, run `EventSheets.doctor()` over a fixture project state, and pin that your finding appears with the right severity.

## 10. Tips and Common Mistakes

- **Never reach past the facade.** Dock internals (`_` members) move between releases; the extraction refactors rename and relocate them freely. `EventSheets` is the only surface with a stability promise.
- **Never cache rows across `edit()` calls.** Undo commits replace resources with snapshot duplicates. The row you held is now detached from the sheet; re-fetch from `current_sheet()`.
- **Return `false` for no-ops.** An `edit()` mutation that changed nothing should say so, or the user gets an undo step that does nothing.
- **Definitions are immutable.** `find_ace()` and `class_vocabulary()` hand you session-cached shared instances. Mutating one changes it for every tab; bake per-row changes into the row's own fields instead.
- **`compile()` and `echo()` result key is `"output"`.** Reading `"source"` gets you an empty string that compares equal to other empty strings, which makes broken tests pass.
- **Palette titles are the identity.** Re-registering a title replaces the old command, so a plugin reload never duplicates entries; pick titles that read like actions ("Collapse All Regions").
