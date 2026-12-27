# Pack-builder shared library (no class_name: tool scripts stay out of the global namespace). save_pack
# compiles the in-memory sheet straight to a banner-less .gd - the .gd IS the pack (the editable event
# sheet AND the runtime script), with no .tres companion. audit_addons enforces no-drift: every shipped
# .gd must re-import and recompile to itself byte-for-byte.
@tool

# Lives WITH the shipped packs (eventsheet_addons/), not the editor addon (addons/eventsheet/), so a
# generated pack stays self-contained - removing the editor never dangles its @icon (clean_removal_test).
const BEHAVIOR_ICON := "res://eventsheet_addons/behavior.svg"

# Where save_pack writes. Empty (the only value the build tool ever uses) means the shipped path
# the builder asked for. A gate that wants to regenerate a pack WITHOUT touching the repository
# sets a temporary directory here, calls the builder's build(), reads the file back and clears this
# again - the pack is then produced by the real builder through the real pipeline, so a builder
# that no longer reproduces its shipped pack fails instead of hiding until someone rebuilds.
static var output_override_dir: String = ""


## The order the members are DECLARED in a builder is the order they are emitted in, so a
## builder's `sheet.variables` order is part of the shipped pack, not a private detail: change it
## and the pack's file, its head bars and any .tres saved against it all change with it.
##
## `versioned` false leaves the pack without an `@ace_version` line: a script that holds no vocabulary of its
## own (the old name of a renamed node, which only extends the new one) has nothing to version, and the line
## would be the first doc comment Godot reads for the class, hiding the sentence that says what it is.
static func save_pack(sheet: EventSheetResource, base_path: String, icon_path: String = BEHAVIOR_ICON, versioned: bool = true) -> bool:
	# The whole pack pipeline (icon auto-detect, the four byte-gated de-coding lifts, stable
	# row uids, banner-less .gd-is-the-pack compile) lives on the PUBLIC API now -
	# EventSheets.publish_pack - so the bundled builders, the dock's Export Addon flow, and
	# third-party tooling all publish through one seam and can never drift apart. This wrapper
	# only adds the builder conveniences: the shared behaviour icon as the default fallback,
	# and the build-log line.
	# Every bundled pack ships versioned (builders may set their own; 1.0.0 is the floor) -
	# the Addon Pack banner chip shows it and future update tooling compares against it.
	if versioned and sheet.addon_version.strip_edges().is_empty():
		sheet.addon_version = "1.0.0"
	# The pack-local icon is resolved against the path the builder ASKED for, not the path the
	# bytes land on, so a redirected build still emits the shipped @icon line.
	if sheet.custom_class_icon.strip_edges().is_empty():
		var local_icon: String = base_path.get_base_dir() + "/icon.svg"
		if FileAccess.file_exists(local_icon):
			sheet.custom_class_icon = local_icon
	_name_choices(sheet)
	var write_path: String = base_path
	if not output_override_dir.is_empty():
		write_path = output_override_dir.path_join(base_path.get_file())
	var compile_result: Dictionary = EventSheets.publish_pack(sheet, write_path, icon_path)
	if not bool(compile_result.get("success", false)):
		push_error("Failed to compile %s.gd: %s" % [base_path, compile_result.get("errors")])
		return false
	print("[build_sample_behaviors] built %s (.gd), warnings: %s" % [base_path.get_file(), compile_result.get("warnings")])
	return true


## Names the words a verb's choice parameter accepts, as constants a game script can use instead of typing the
## word: a verb that takes `ease: String` and is shown as a dropdown gets `EASE_LINEAR`, `EASE_EASE_IN` ... in a
## block of its own, each carrying the dropdown's own label as its note, and the verb's description says
## where they are. The constants are the same text the row stores, so a saved scene and a row that passes
## the word keep working. The naming is the one the earlier passes used: the parameter, then the word, in
## capitals. A parameter whose words the pack already names (any constant holding that text) is left alone,
## so the packs that were done by hand keep their own spelling.
static func _name_choices(sheet: EventSheetResource) -> void:
	var named: Dictionary = {}
	var taken: Dictionary = {}
	var constant_line: RegEx = RegEx.create_from_string("^const ([A-Z][A-Z0-9_]*)(?:: String)? :?= \"([^\"]*)\"")
	for entry: Variant in sheet.events:
		if entry is RawCodeRow:
			for line: String in (entry as RawCodeRow).code.split("
"):
				var found: RegExMatch = constant_line.search(line)
				if found != null:
					named[found.get_string(2)] = true
					taken[found.get_string(1)] = true
	var lines: PackedStringArray = PackedStringArray()
	for function_resource: Variant in sheet.functions:
		if not (function_resource is EventFunction):
			continue
		var event_function: EventFunction = function_resource as EventFunction
		for parameter: ACEParam in event_function.params:
			var words: Array = _choice_words(parameter)
			if words.is_empty() or not _is_unnamed(words, named):
				continue
			var names: PackedStringArray = PackedStringArray()
			for word: Array in words:
				var constant_name: String = _choice_constant_name(parameter.id, str(word[0]))
				names.append(constant_name)
				if not taken.has(constant_name):
					taken[constant_name] = true
					lines.append("## %s" % _choice_note(str(word[0]), str(word[1])))
					lines.append("const %s := \"%s\"" % [constant_name, str(word[0])])
			if event_function.description.strip_edges().is_empty() or event_function.description.contains(" the constants %s" % names[0]):
				continue
			var closing: String = " " if event_function.description.ends_with(".") else ". "
			event_function.description += "%sThe words for %s are the constants %s." % [closing, parameter.id, ", ".join(names)]
	if lines.is_empty():
		return
	var block: RawCodeRow = RawCodeRow.new()
	block.code = "# --- Choices (the words the choice parameters take; saved scenes keep them) ---
" + "
".join(lines)
	var at: int = 0
	while at < sheet.events.size() and sheet.events[at] is CommentRow:
		at += 1
	sheet.events.insert(at, block)


## The [word, label] pairs a parameter offers, or [] when it offers none or any of them is not text.
static func _choice_words(parameter: ACEParam) -> Array:
	var words: Array = []
	for option: Variant in parameter.options:
		var word: String = ""
		var label: String = ""
		if option is Dictionary:
			word = str((option as Dictionary).get("key", ""))
			label = str((option as Dictionary).get("label", word))
		elif option is String:
			# `word=label` is how a pack writes a word with a note of its own; a bare word is its own label.
			word = (option as String).get_slice("=", 0).strip_edges()
			label = (option as String).substr((option as String).find("=") + 1).strip_edges() if (option as String).contains("=") else word
		else:
			return []
		if word.is_empty() or word.is_valid_int() or word.is_valid_float():
			return []
		words.append([word, label])
	return words


## True unless every word of the set is already held by a constant the pack has.
static func _is_unnamed(words: Array, named: Dictionary) -> bool:
	for word: Array in words:
		if not named.has(str(word[0])):
			return true
	return false


static func _choice_constant_name(parameter_id: String, word: String) -> String:
	var spelled: String = ("%s_%s" % [parameter_id, word]).to_upper()
	var out: String = ""
	for character: String in spelled:
		out += character if (character >= "A" and character <= "Z") or (character >= "0" and character <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_suffix("_")


static func _choice_note(word: String, label: String) -> String:
	var text: String = label.strip_edges()
	if text.is_empty() or text == word:
		return "The word %s." % word
	return "%s." % text.trim_suffix(".")


## Shared shape for the spring/tween builders: one exposed-as-ACE function. The optional
## display_template is the authored row SENTENCE ("Heal [b]{amount}[/b] HP") - it round-trips
## as `## @ace_display_template(...)` and may carry BBCode-lite ([b]/[i]) for the event-sheet
## styled read; empty keeps the auto-derived "Name {param}" form (which the viewport already
## bolds automatically).
##
## A PARAMETER MAY SAY WHAT IT IS FOR. Each entry of `params` is `[id, type]`, and a THIRD entry is
## that parameter's own help - the sentence the picker and the help strip show under its box, which
## the compiler writes out as `## @ace_param(id, help: ...)`. Without it a pack's parameters ship
## with a name and a type and nothing else, which every builtin verb would fail its own gate for.
## The third entry is optional so no existing builder has to change.
##
## A STARTING VALUE HAS A KIND, AND YOUR TEMPLATE DECIDES WHICH. `parameter.default_value` is text a
## field holds; whether that text needs quotes depends on how your codegen template inserts it, and
## nothing can work that out for you. Say which on `parameter.default_spelling`:
##   template quotes the slot - `add_effect("{called}", {strength})`  ->  default_spelling = "word"
##       default_value is the bare word (`vignette`), and "" is a row that opens on a cleared box.
##   template does not - `moment({moment_name}, {strength})`          ->  default_spelling = "code"
##       default_value is GDScript taken verbatim: `"impact"`, quotes and all, or `Vector2(1, 1)`.
##   a number or a bare word either way                               ->  leave it empty
##       the shorthand, and what nearly every parameter in the fleet is.
## Left empty, the value ships as a plain `default:`, whose quote pair BOTH annotation readers trim -
## so a `"impact"` written that way arrives bare and an unquoted slot emits `moment(impact, 1)`, an
## undefined identifier in a row that looked right on the canvas. An empty value ships as no default
## at all, which leaves the method's own GDScript default in charge - `""` in a signature then
## reaches a quoted slot as its source text and writes four quote characters where a name belonged.
## Those were the two faces of one defect across eighteen shipped rows; spelling the kind is the fix.
##
## THERE IS NO SLOT FOR IT ON A `params` ROW - a row is `[id, type, help]` and nothing more. Set it
## on the ACEParam once the function exists, which is the walk every builder's own `_default` helper
## already does over `sheet.functions[sheet.functions.size() - 1].params`:
##     parameter.default_value = ""
##     parameter.default_spelling = "word"
## A pack authored from real source files under `src/` writes it into the annotation line instead -
## `## @ace_param(called, default_word: "", desc: "...")` - and never reaches this maker at all.
static func append_function(sheet: EventSheetResource, function_name: String, display_name: String, category: String, description: String, params: Array, body: String, display_template: String = "") -> void:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = function_name
	event_function.expose_as_ace = true
	event_function.ace_display_name = display_name
	event_function.ace_category = category
	event_function.description = description
	event_function.display_template = display_template
	for param_pair: Array in params:
		var parameter: ACEParam = ACEParam.new()
		parameter.id = str(param_pair[0])
		parameter.type_name = str(param_pair[1])
		if param_pair.size() > 2:
			parameter.description = str(param_pair[2])
		event_function.params.append(parameter)
	var body_row: RawCodeRow = RawCodeRow.new()
	body_row.code = body
	event_function.events.append(body_row)
	sheet.functions.append(event_function)


## The class-level GDScript a pack adds so an action given a name nothing answers to says so ONCE: a
## private set of the names already reported, and `_say_missing`, which the action calls where it used
## to return without a word. `label` is the pack's name as a person says it ("Simple Abilities"). The
## warning names the node, the row's action in the words the sheet shows, the name that was not found
## and the names that do exist. The action still does nothing: only the silence changes. It is plain
## GDScript with no plugin dependency, so it is English and carries no translation key.
static func missing_name_block(label: String) -> String:
	return "\n".join(PackedStringArray([
		"## Names this node has already said it could not find, so a row that runs every frame says it once.",
		"var _said_missing: Dictionary = {}",
		"",
		"## Warns once per key that a row could not do what it was asked; the row itself does nothing more.",
		"func _say_once(key: String, sentence: String) -> void:",
		"\tif _said_missing.has(key):",
		"\t\treturn",
		"\t_said_missing[key] = true",
		"\tvar where: String = str(get_path()) if is_inside_tree() else str(name)",
		"\tpush_warning(\"" + label + " on %s: %s\" % [where, sentence])",
		"",
		"## The names a row could have meant, as a phrase: the first eight, sorted, or that none exist yet.",
		"func _list_names(known: Array) -> String:",
		"\tvar names: PackedStringArray = PackedStringArray()",
		"\tfor each: Variant in known:",
		"\t\tnames.append(str(each))",
		"\tnames.sort()",
		"\tif names.is_empty():",
		"\t\treturn \"none exist yet\"",
		"\treturn \"there are: \" + \", \".join(names.slice(0, 8)) + (\", and more\" if names.size() > 8 else \"\")",
		"",
		"## Warns once per missing name that a row was given a name nothing here answers to, and lists the names that do exist.",
		"func _say_missing(action: String, what: String, wrong: String, known: Array, advice: String) -> void:",
		"\tif _said_missing.has(what + \":\" + wrong):",
		"\t\treturn",
		"\t_say_once(what + \":\" + wrong, \"%s did nothing, because no %s is called \\\"%s\\\" (%s) - %s.\" % [action, what, wrong, _list_names(known), advice])"
	]))


## Gives a movement pack ONE warning, said once per node when the pack's host is a rigid body. A pack
## that writes its host's position or scale every frame fights the physics engine for a RigidBody2D or
## RigidBody3D (jitter, snapping back, passing through walls); what the pack does is a promise, so only
## the silence changes. The row is an On ready event, and a node is ready once, which is what makes it
## once per node: no table of what was said is needed (the missing-name block above keeps one because
## its rows run every frame). It reads like the missing-name warnings: the pack's name, the node's path,
## then what is wrong and what to do. `label` is the pack's name as a person says it ("Move To"),
## `body_class` is "RigidBody2D" or "RigidBody3D", `writes` is what it changes ("position", "position and
## scale") and `child_example` is a node a person would put it on instead ("Sprite2D"). Plain GDScript with
## no plugin dependency, so the sentence is English and carries no translation key.
static func rigid_body_host_warning(sheet: EventSheetResource, label: String, body_class: String, writes: String, child_example: String) -> void:
	var sentence: String = "this behaviour moves a %s by changing its %s, but the physics engine moves that body too, so the two will fight (jitter, snapping back, passing through walls). Put the behaviour under a node that is not a physics body, such as the %s inside it, or move the body with apply_central_impulse() or its linear_velocity instead." % [body_class, writes, child_example]
	var message: String = "\"" + label + " on %s: " + sentence + "\" % (str(get_path()) if is_inside_tree() else str(name))"
	# A pack that already writes its own `func _ready()` in a verbatim block cannot take a second one:
	# the warning goes at the top of that body instead.
	for entry: Variant in sheet.events:
		var block: RawCodeRow = entry as RawCodeRow
		if block != null and block.code.contains("func _ready() -> void:\n"):
			block.code = block.code.replace("func _ready() -> void:\n", "func _ready() -> void:\n\tif host is %s:\n\t\tpush_warning(%s)\n" % [body_class, message])
			return
	var row: EventRow = EventRow.new()
	row.trigger_provider_id = "Core"
	row.trigger_id = "OnReady"
	var condition: ACECondition = ACECondition.new()
	condition.provider_id = "Core"
	condition.ace_id = "ExpressionIsTrue"
	condition.params = {"expr": "host is " + body_class}
	row.conditions.append(condition)
	var action: ACEAction = ACEAction.new()
	action.provider_id = "Core"
	action.ace_id = "PushWarning"
	action.params = {"message": message}
	row.actions.append(action)
	sheet.events.append(row)


## Declares a REQUIRED resource slot on a behavior pack - the data-driven-config helper. Adds an
## exported var (a Resource slot the user drags a .tres onto) marked `required`, so the Inspector shows a
## "required" warning on the field while it is empty - the "you forgot to attach it" safety net a
## beginner needs, with no boilerplate. (This is the plugin's own required-field marker, the same one the
## EnemyStats Custom Resource showcase uses for its portrait; it is the intended way to flag a missing
## reference in the Inspector, and it stays warning-free because the compiler owns the config-warnings
## hook.) The slot is typed Resource (generic) on purpose: a pack cannot reference another pack's class
## name at build time, and any resource - including your Custom Resource .tres - is a Resource.
## `display_name` seeds the tooltip; call it once per resource.
static func require_resource(sheet: EventSheetResource, var_name: String, display_name: String, description: String) -> void:
	sheet.variables[var_name] = {"type": "Resource", "default": null, "exported": true,
		"attributes": {"required": true, "tooltip": "%s. %s" % [display_name, description]}}


## _append_function, but returning the function for return-type tweaks.
##
## A parameter may say what it is for here too: a THIRD entry on a `params` row is that
## parameter's own help, exactly as `append_function` above takes it. It is load-bearing twice
## over, because this is the maker behind every CONDITION and EXPRESSION in the fleet: the
## sentence is the help the picker shows under the box, AND it is what the compiler needs before
## it writes an `## @ace_param(...)` line at all - so a parameter that says nothing also ships no
## starting value, and a default set on one would be metadata that never left the builder. A
## starting value that IS set says its kind on `parameter.default_spelling`: "word" for text your
## template's own quotes receive (and the only spelling that can say EMPTY), "code" for GDScript an
## unquoted slot receives verbatim, empty for the plain shorthand a number or a bare word wants.
## Neither has a slot on a `params` row: set both on the ACEParam of the function this hands back.
static func exposed_function(function_name: String, display_name: String, category: String, description: String, params: Array, body: String) -> EventFunction:
	var event_function: EventFunction = EventFunction.new()
	event_function.function_name = function_name
	event_function.expose_as_ace = true
	event_function.ace_display_name = display_name
	event_function.ace_category = category
	event_function.description = description
	for param_pair: Array in params:
		var parameter: ACEParam = ACEParam.new()
		parameter.id = str(param_pair[0])
		parameter.type_name = str(param_pair[1])
		if param_pair.size() > 2:
			parameter.description = str(param_pair[2])
		event_function.params.append(parameter)
	var body_row: RawCodeRow = RawCodeRow.new()
	body_row.code = body
	event_function.events.append(body_row)
	return event_function


## Appends a bool-returning exposed function - a Condition in the picker. (Same helper the
## currency_ledger builder grew locally; hoisted here so every data pack shares one shape.)
static func condition(sheet: EventSheetResource, function_name: String, display_name: String, category: String, description: String, params: Array, body: String) -> void:
	var fn: EventFunction = exposed_function(function_name, display_name, category, description, params, body)
	fn.return_type = TYPE_BOOL
	sheet.functions.append(fn)


## Sets authored display SENTENCES on named exposed verbs - the BBCode-styled row read
## ("Heal [b]{amount}[/b] HP": [b] bold around values, [i] italic around node params).
## Round-trips as `## @ace_display_template(...)`. Same name-addressing as feature_verbs;
## call it right beside it: Lib.verb_sentences(sheet, {"heal": "Heal [b]{amount}[/b] HP"}).
static func verb_sentences(sheet: EventSheetResource, sentences: Dictionary) -> void:
	var missing: Array = sentences.keys()
	for function_resource: Resource in sheet.functions:
		if function_resource is EventFunction and sentences.has((function_resource as EventFunction).function_name):
			(function_resource as EventFunction).display_template = str(sentences[(function_resource as EventFunction).function_name])
			missing.erase((function_resource as EventFunction).function_name)
	if not missing.is_empty():
		push_warning("verb_sentences: no function named %s on this sheet (typo?)" % str(missing))


## Teaches the reader the lines these verbs are written as on a node or global that wears the pack, so a
## sheet that calls `$Settings.load_bindings()` (or the bare global `Settings.load_bindings()`) reads as the
## pack's own row - its name and its sentence - rather than as a call of some method. `receivers` are the
## spellings of the thing the call is made on, written as they stand in the file (`$Settings`, `Settings`);
## `verbs` maps a function name to the rest of the line, value spans marked as in a lift example
## (`build_controls_page([[container|argument: $Column/Controls]])`). Only the words change: the line a
## person wrote is baked onto the row as its template, so a file saves back byte for byte.
static func verb_spellings(sheet: EventSheetResource, receivers: Array, verbs: Dictionary) -> void:
	var missing: Array = verbs.keys()
	for function_resource: Resource in sheet.functions:
		if not (function_resource is EventFunction):
			continue
		var function_name: String = (function_resource as EventFunction).function_name
		if not verbs.has(function_name):
			continue
		missing.erase(function_name)
		var examples: PackedStringArray = PackedStringArray()
		for receiver: Variant in receivers:
			examples.append("%s.%s" % [str(receiver), str(verbs[function_name])])
		(function_resource as EventFunction).lift_examples = examples
	if not missing.is_empty():
		push_warning("verb_spellings: no function named %s on this sheet (typo?)" % str(missing))


## Marks the named exposed functions FEATURED - the pack's hero verbs, starred + bold at the
## top of their picker section. Call once at the end of a builder with the 1-3 verbs a new
## user should meet first: Lib.feature_verbs(sheet, ["take_damage", "heal"]).
static func feature_verbs(sheet: EventSheetResource, function_names: Array) -> void:
	var missing: Array = function_names.duplicate()
	for function_resource: Resource in sheet.functions:
		if function_resource is EventFunction and function_names.has((function_resource as EventFunction).function_name):
			(function_resource as EventFunction).featured = true
			missing.erase((function_resource as EventFunction).function_name)
	if not missing.is_empty():
		push_warning("feature_verbs: no function named %s on this sheet (typo?)" % str(missing))


## Appends a value-returning exposed function - an Expression - with the given return type
## (TYPE_FLOAT / TYPE_INT / TYPE_STRING / TYPE_BOOL / TYPE_ARRAY / TYPE_VECTOR2 ...).
static func number(sheet: EventSheetResource, function_name: String, display_name: String, category: String, description: String, params: Array, body: String, ret: int) -> void:
	var fn: EventFunction = exposed_function(function_name, display_name, category, description, params, body)
	fn.return_type = ret
	sheet.functions.append(fn)


# ── Shared light-behaviour runtime ───────────────────────────────────────────────────────
# The two light behaviours (flicker, pulse) both have to answer the same question before they can
# touch anything: which property does THIS host spell brightness with. Godot spells it `energy` on a
# 2D light and `light_energy` on a 3D one, spells reach three more ways again, and neither light
# class is the other's parent - so a behaviour that works on any light has to ask its host rather
# than name a class. That question is one block, emitted verbatim by both packs, so a fix lands once.


## The binding block both light behaviours open with: the resolved brightness property, the helpers
## that fill it in, and the one line that writes a frame of the effect. Everything here is
## `_`-prefixed, so none of it publishes as vocabulary - it is the plumbing under the verbs that do.
##
## `reach_knob` names the pack's own "scale the reach too" export, for a pack that HAS one - the
## flicker does (`also_flicker_reach`), the pulse does not. A pack that names none gets no reach
## plumbing at all: two members it never fills and a branch it never runs are three things a reader
## of the shipped sheet has to work out are dead.
static func light_binding_lines(reach_knob: String = "") -> PackedStringArray:
	var scales_reach: bool = not reach_knob.strip_edges().is_empty()
	var lines: PackedStringArray = PackedStringArray([
		"## Name of the host's brightness property: energy in 2D, light_energy in 3D.",
		"var _brightness_property: String = \"\""
	])
	if scales_reach:
		lines.append_array(PackedStringArray([
			"## Name of the host's reach property; empty for lights with none.",
			"var _reach_property: String = \"\"",
			"## Reach the light was authored with; the flicker scales around it.",
			"var _authored_reach: float = 0.0"
		]))
	lines.append_array(PackedStringArray([
		"",
		"## The first of these properties the host really has. `in` on an object is the honest",
		"## question: it answers for a project's own subclass of a light exactly as it does for the",
		"## engine's classes, with no list of class names here to keep in step with the engine.",
		"func _first_property_of(candidates: PackedStringArray) -> String:",
		"\tfor candidate: String in candidates:",
		"\t\tif host != null and candidate in host:",
		"\t\t\treturn candidate",
		"\treturn \"\"",
		"",
		"## Binds to the parent light: finds the property it spells brightness with%s." % (
			", and remembers the reach it was authored with" if scales_reach else ""),
		"## False means the parent is not a light at all, which is the one setup mistake to warn about.",
		"func _bind_to_light() -> bool:",
		"\t_brightness_property = _first_property_of(PackedStringArray([\"energy\", \"light_energy\"]))"
	]))
	if scales_reach:
		lines.append_array(PackedStringArray([
			"\t_reach_property = _first_property_of(PackedStringArray([\"texture_scale\", \"omni_range\", \"spot_range\"]))",
			"\tif not _reach_property.is_empty():",
			"\t\t_authored_reach = float(host.get(_reach_property))"
		]))
	lines.append_array(PackedStringArray(["\treturn not _brightness_property.is_empty()", ""]))
	if not scales_reach:
		lines.append_array(PackedStringArray([
			"## Writes one frame of the effect. Brightness is all this pack moves.",
			"func _apply_light(brightness: float) -> void:",
			"\thost.set(_brightness_property, brightness)"
		]))
		return lines
	lines.append_array(PackedStringArray([
		"## Writes one frame of the effect: brightness always, and reach whenever %s asked for it." % reach_knob,
		"## The scale is around the reach the scene was AUTHORED with rather than around the current",
		"## one, so a scale of 1 is the way back - which is what a stopped effect settles on. Skipping",
		"## the write for a scale of 1 is how a torch put out mid-flicker kept the radius of the frame",
		"## it happened to die on.",
		"func _apply_light(brightness: float, reach_scale: float) -> void:",
		"\thost.set(_brightness_property, brightness)",
		"\tif %s and not _reach_property.is_empty():" % reach_knob,
		"\t\thost.set(_reach_property, _authored_reach * reach_scale)"
	]))
	return lines


# ── Shared shader-effect runtime ─────────────────────────────────────────────────────────
# The five node effect packs (hit flash, dissolve, outline, grayscale, wave) each ship one shader
# and turn its dials. Everything under the verbs is the same question in all five - which material
# am I allowed to write on, and how does one dial get from here to there over time - so it is one
# block emitted verbatim into each of them, and a fix lands once.


## The block every shader-effect pack opens with: the private-copy knob, the material it writes
## through, and the three helpers its verbs are made of. Everything here is `_`-prefixed apart from
## the knob, so none of it publishes as vocabulary.
##
## `pack_name` and `shader_file` are only spoken in the one warning a mis-set node produces, and
## naming them there is what makes that warning worth reading.
## `previews` is true for a behaviour with a Preview button: in the editor it then always works on a
## copy, so a preview never writes into a material other nodes share (Stop puts the original back).
static func effect_material_lines(pack_name: String, shader_file: String, previews: bool = false) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray([
		"# Give this node its own copy of the material before anything turns a dial on it. A material",
		"# is a RESOURCE, so every node pointing at the same file SHARES it: turn a dial on one goblin",
		"# and every goblin wearing that file turns with it. On is the safe answer and the one you",
		"# almost always want. Off when a whole row of nodes really should react together, which is the",
		"# one case where sharing is the feature rather than the bug.",
		"## Give this node its own copy of the material so dials affect only it.",
		"@export var own_material: bool = true",
		"",
		"## The material this behaviour writes through, resolved on first use so the copy is taken once.",
		"var _worn: ShaderMaterial = null",
		"",
		"## Dial changes running now, by dial name; a new call replaces the old.",
		"var _walks: Dictionary = {}",
		"",
		"## True once the missing-material warning was shown, so it shows once.",
		"var _warned: bool = false",
		"",
		"## The material to write on, copied on first use when own_material is on. Null means the parent",
		"## wears no ShaderMaterial at all: attaching the pack copies %s into the project and assigns it," % shader_file,
		"## so a null here means it was cleared afterwards.",
		"func _effect_material() -> ShaderMaterial:",
		"\tif _worn != null:",
		"\t\treturn _worn",
		"\tif host == null:",
		"\t\treturn null",
		"\tvar found: ShaderMaterial = host.material as ShaderMaterial",
		"\tif found == null:",
		"\t\tif not _warned:",
		"\t\t\t_warned = true",
		"\t\t\tpush_warning(\"%s needs its parent to wear the %s material. Add the pack again, or set the material in the Inspector.\")" % [pack_name, shader_file],
		"\t\treturn null",
		"\t_worn = found.duplicate() if own_material else found",
		"\thost.material = _worn",
		"\t_seed_dials()",
		"\treturn _worn",
		""
	])
	if previews:
		var take_copy: int = lines.find("\t_worn = found.duplicate() if own_material else found")
		lines[take_copy] = "\t_worn = found.duplicate() if (own_material or _previewing) else found"
		lines.insert(take_copy, "\t# While previewing, always work on a copy, so a material other nodes share is never written to.")
	lines.append_array(seed_dials_lines("_worn"))
	lines.append_array(PackedStringArray([
		"",
		"## Turns one dial straight away, ending any walk that was moving it.",
		"func _set_dial(dial: String, value: Variant) -> void:",
		"\tvar used: ShaderMaterial = _effect_material()",
		"\tif used == null:",
		"\t\treturn",
		"\t_stop_walk(dial)",
		"\tused.set_shader_parameter(dial, value)",
		"",
		"## Walks one dial to a value over a number of seconds and hands the tween back, so a verb can",
		"## wait on it or hang something off its end. No time at all - or no scene tree to run a tween",
		"## in - is a straight set rather than a tween nobody can see. A walk replaces whatever walk was",
		"## already on that dial.",
		"func _walk_dial(dial: String, to_value: float, seconds: float) -> Tween:",
		"\tvar used: ShaderMaterial = _effect_material()",
		"\tif used == null:",
		"\t\treturn null",
		"\t_stop_walk(dial)",
		"\tif seconds <= 0.0 or not is_inside_tree():",
		"\t\tused.set_shader_parameter(dial, to_value)",
		"\t\treturn null",
		"\tvar walk: Tween = create_tween()",
		"\t# `shader_parameter/<name>` is how Godot addresses a uniform as a property, which is what lets",
		"\t# one tween move it with no per-frame code here at all.",
		"\twalk.tween_property(used, \"shader_parameter/\" + dial, to_value, seconds)",
		"\t_walks[dial] = walk",
		"\treturn walk",
		"",
		"## Ends the walk on one dial, if there is one, leaving the dial wherever it had got to.",
		"func _stop_walk(dial: String) -> void:",
		"\tvar walk: Tween = _walks.get(dial, null)",
		"\tif walk != null and walk.is_valid():",
		"\t\twalk.kill()",
		"\t_walks.erase(dial)",
		"",
		"## What a dial reads right now. An un-set uniform reads back as null rather than as the value",
		"## the shader declares for it, which is the fault every effect pack hits once, so the value the",
		"## caller knows the shader starts at is what an unwritten dial answers with.",
		"func _dial(dial: String, when_unset: float) -> float:",
		"\tvar used: ShaderMaterial = _worn",
		"\tif used == null and host != null:",
		"\t\tused = host.material as ShaderMaterial",
		"\tif used == null:",
		"\t\treturn when_unset",
		"\tvar held: Variant = used.get_shader_parameter(dial)",
		"\treturn when_unset if held == null else float(held)"
	]))
	return lines


## The one-time seeding block, for any pack that walks a dial on a material it holds in `member`.
##
## Godot answers get_shader_parameter with NULL for a uniform nothing has written yet - not with the
## value the file declares - so `shader_parameter/<dial>` is not a property a tween can even address
## until something has written it once. The engine knows the declared value and is asked for it here.
## This is the fault every effect pack hits exactly once, which is why it is one block rather than
## six: the five node packs seed on the first write, and the screen layer seeds when it starts.
static func seed_dials_lines(member: String) -> PackedStringArray:
	return PackedStringArray([
		"## Writes every dial the shader declares, once, before anything reads or walks one. An un-set",
		"## uniform reads back as null rather than as the shader's own value, and a tween cannot even",
		"## address `shader_parameter/<dial>` until it has been written.",
		"func _seed_dials() -> void:",
		"\tif %s == null or %s.shader == null:" % [member, member],
		"\t\treturn",
		"\tfor declared: Dictionary in %s.shader.get_shader_uniform_list():" % member,
		"\t\tvar dial: String = str(declared.get(\"name\", \"\"))",
		"\t\tif dial.is_empty() or %s.get_shader_parameter(dial) != null:" % member,
		"\t\t\tcontinue",
		"\t\tvar starts_at: Variant = RenderingServer.shader_get_parameter_default(",
		"\t\t\t%s.shader.get_rid(), dial)" % member,
		"\t\t# A renderer that draws nothing - a headless run, a dedicated server - knows no shader",
		"\t\t# defaults and answers null. The declared TYPE is still known, so an empty one of that is",
		"\t\t# written instead: the dial is addressable, and its value is never seen because nothing",
		"\t\t# is being drawn.",
		"\t\tif starts_at == null:",
		"\t\t\tstarts_at = type_convert(starts_at, int(declared.get(\"type\", TYPE_NIL)))",
		"\t\t%s.set_shader_parameter(dial, starts_at)" % member
	])


# ── Shared Juice runtime blocks ──────────────────────────────────────────────────────────
# The screen-FX overlay (bundled shader + build/visibility helpers) is identical in the 2D and 3D
# Juice packs; single-sourcing it here means a fix (or the un-set-uniform-null crash fix) lands ONCE
# and both packs regenerate from it. Emission stays byte-identical, so the drift audit still passes.


## The full-screen FX overlay block: one shader with four dials (vignette / chromatic aberration /
## the chromatic shake's directional split / radial speed lines), built on first use and hidden when
## every dial is 0. Both Juice packs append this verbatim as their fx overlay block. The paired verbs
## (Pulse Vignette / Chromatic Kick / Chromatic Shake / Set Speed Lines) are per-pack (their help text
## differs) but share the same bodies below.
static func juice_fx_overlay_lines() -> PackedStringArray:
	return PackedStringArray([
		"# The screen-FX overlay: one full-screen shader with four dials (vignette, chromatic",
		"# aberration, the chromatic shake's directional split, radial speed lines) built on first use,",
		"# hidden whenever every dial is 0.",
		"## Screen layer that holds the full-screen effects.",
		"var _fx_layer: CanvasLayer = null",
		"## Full-screen rectangle the effect shader draws on.",
		"var _fx_rect: ColorRect = null",
		"## Shader material that draws the vignette and colour fringing.",
		"var _fx_material: ShaderMaterial = null",
		"## The tween easing the vignette.",
		"var _vignette_tween: Tween = null",
		"## The tween easing the colour fringing.",
		"var _chroma_tween: Tween = null",
		"# The Screen FX pack's Set Effect Quality row writes it. A game without that pack may set it by hand.",
		"## Engine meta key holding how much work screen effects do: 0 is full, 1 is lighter.",
		"const EFFECT_QUALITY_META: StringName = &\"effect_quality\"",
		"## Group of the nodes that change over at once when the effect quality is set.",
		"const EFFECT_QUALITY_GROUP: StringName = &\"effect_quality\"",
		"## Shader source for the vignette and colour fringing.",
		"const _FX_SHADER: String = \"\"\"",
		"shader_type canvas_item;",
		"uniform sampler2D screen_texture: hint_screen_texture, filter_linear_mipmap;",
		"uniform float vignette_strength = 0.0;",
		"uniform vec4 vignette_color: source_color = vec4(0.0, 0.0, 0.0, 1.0);",
		"uniform float chroma_strength = 0.0;",
		"uniform vec2 chroma_shift = vec2(0.0, 0.0);",
		"uniform float chroma_intensity = 0.0;",
		"uniform float speed_lines = 0.0;",
		"",
		"void fragment() {",
		"\tvec2 uv = SCREEN_UV;",
		"\tvec2 centered = uv - vec2(0.5);",
		"\tvec2 chroma_offset = centered * chroma_strength * 0.03;",
		"\tvec3 col = vec3(",
		"\t\ttexture(screen_texture, uv + chroma_offset).r,",
		"\t\ttexture(screen_texture, uv).g,",
		"\t\ttexture(screen_texture, uv - chroma_offset).b);",
		"\t// The SHAKE's split, on top of the kick's: the kick pulls the channels apart outwards from",
		"\t// the middle, while this slides the whole screen's channels along one direction that moves.",
		"\t// Red leads, green trails the other way, blue overshoots four times as far, and a fourth,",
		"\t// nearer tap ghosts behind the three - the smear that reads as impact rather than as a lens.",
		"\t// Behind a gate, because those are FOUR more reads of the screen per pixel and the overlay",
		"\t// is also on screen for a vignette or for speed lines, with no shake anywhere near it.",
		"\tif (chroma_intensity > 0.0) {",
		"\t\tvec3 shaken = vec3(",
		"\t\t\ttexture(screen_texture, uv + chroma_shift).r,",
		"\t\t\ttexture(screen_texture, uv - chroma_shift).g,",
		"\t\t\ttexture(screen_texture, uv + chroma_shift * 4.0).b);",
		"\t\tshaken = mix(shaken, texture(screen_texture, uv + chroma_shift * 1.25).rgb, 0.25);",
		"\t\tcol = mix(col, shaken, clamp(chroma_intensity, 0.0, 1.0));",
		"\t}",
		"\tfloat vignette = smoothstep(0.35, 1.0, length(centered) * 1.5) * vignette_strength;",
		"\tcol = mix(col, vignette_color.rgb, clamp(vignette, 0.0, 1.0));",
		"\tfloat angle = atan(centered.y, centered.x);",
		"\tfloat streak = step(0.86, fract(sin(floor(angle * 60.0) + floor(TIME * 24.0) * 7.0) * 43758.545));",
		"\tfloat ring = smoothstep(0.2, 0.65, length(centered));",
		"\tcol = mix(col, vec3(1.0), streak * ring * clamp(speed_lines, 0.0, 1.0) * 0.65);",
		"\tCOLOR = vec4(col, 1.0);",
		"}",
		"\"\"\"",
		"",
		"## @ace_hidden",
		"func _ensure_fx_overlay() -> void:",
		"\tif _fx_layer != null or not is_inside_tree():",
		"\t\treturn",
		"\t_fx_layer = CanvasLayer.new()",
		"\t_fx_layer.layer = 91",
		"\tadd_child(_fx_layer)",
		"\t_fx_rect = ColorRect.new()",
		"\t_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE",
		"\t_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)",
		"\t_fx_material = ShaderMaterial.new()",
		"\t_fx_material.shader = Shader.new()",
		"\tadd_to_group(EFFECT_QUALITY_GROUP)",
		"\t# The quality can change while this node is out of the tree.",
		"\ttree_entered.connect(follow_effect_quality)",
		"\tfollow_effect_quality()",
		"\t# Seed every uniform so get_shader_parameter never returns null: reading an un-set uniform",
		"\t# returns null (NOT the shader default), and _fx_update_visibility's float() would fault on it",
		"\t# whenever only one of the effects had been used.",
		"\t_fx_material.set_shader_parameter(\"vignette_strength\", 0.0)",
		"\t_fx_material.set_shader_parameter(\"chroma_strength\", 0.0)",
		"\t_fx_material.set_shader_parameter(\"chroma_shift\", Vector2.ZERO)",
		"\t_fx_material.set_shader_parameter(\"chroma_intensity\", 0.0)",
		"\t_fx_material.set_shader_parameter(\"speed_lines\", 0.0)",
		"\t_fx_rect.material = _fx_material",
		"\t_fx_rect.visible = false",
		"\t_fx_layer.add_child(_fx_rect)",
		"",
		"# A shader that asks for a mipmap filter makes Godot work out a row of softer copies of the screen in every frame it is",
		"# drawn, which is about half of what the overlay costs. Lighter does without them.",
		"## Puts the overlay at the effect quality the game has chosen.",
		"## @ace_hidden",
		"func follow_effect_quality() -> void:",
		"\tif _fx_material == null:",
		"\t\treturn",
		"\tvar code: String = _FX_SHADER",
		"\tif int(Engine.get_meta(EFFECT_QUALITY_META, 0)) == 1:",
		"\t\tcode = code.replace(\"filter_linear_mipmap\", \"filter_linear\")",
		"\tif _fx_material.shader.code != code:",
		"\t\t_fx_material.shader.code = code",
		"",
		"## @ace_hidden",
		"func _fx_update_visibility() -> void:",
		"\tif _fx_rect == null or _fx_material == null:",
		"\t\treturn",
		"\t_fx_rect.visible = float(_fx_material.get_shader_parameter(\"vignette_strength\")) > 0.001 \\",
		"\t\t\tor float(_fx_material.get_shader_parameter(\"chroma_strength\")) > 0.001 \\",
		"\t\t\tor float(_fx_material.get_shader_parameter(\"chroma_intensity\")) > 0.001 \\",
		"\t\t\tor float(_fx_material.get_shader_parameter(\"speed_lines\")) > 0.001"
	])


## The declarations of the Screen FX lookup a Juice pack shares with its twin: the group the post stack joins, the layer once found, the methods a step calls on it and the once-per-scene warning flags.
static func juice_screen_fx_declaration_lines() -> PackedStringArray:
	return PackedStringArray([
		"# Asking the tree for a group is a",
		"# dictionary read, so a game that has no post stack at all pays nothing to be told so again.",
		"## Group the screen effects layer joins so moments can find it.",
		"const POST_STACK_GROUP: StringName = &\"screen_fx_post_stack\"",
		"",
		"# The post stack layer is looked up lazily, and only a found layer is remembered:",
		"# a game whose post stack arrives after the first beat has played - a level that adds its own",
		"# effects, a pause screen built on demand - would otherwise be missed for ever, and every later",
		"# moment would quietly fall back to this pack's own overlay.",
		"## The Screen FX layer this game has, once one has been FOUND.",
		"var _moment_screen: CanvasLayer = null",
		"",
		"## The methods a moment calls on the Screen FX layer; one that lacks any is reported once, by name.",
		"const SCREEN_FX_METHODS: PackedStringArray = [\"shockwave\", \"chromatic_pulse\", \"pulse_post_effect\", \"post_strength\", \"add_post_effect\", \"fade_post_strength\"]",
		"",
		"## True once the Screen FX layer has been checked for the methods a moment calls.",
		"var _moment_screen_checked: bool = false",
		"",
		"# The missing-post-stack warning is said once per scene rather than once per step: a moment that plays on",
		"# every hit would otherwise write the same sentence sixty times a second, which is how a warning",
		"# stops being read at all.",
		"## Whether the missing post stack has already been mentioned in the current scene.",
		"var _moment_told_screen: bool = false",
		"## Scene in which the missing post stack was last mentioned, so it is said once per scene.",
		"var _moment_told_scene: Node = null",
	])


## The functions of the Screen FX lookup both Juice packs share: finding the post stack layer, and saying once per scene that a step wanted one and the game has none.
static func juice_screen_fx_function_lines() -> PackedStringArray:
	return PackedStringArray([
		"## The Screen FX layer this game has, or null. THE POINT OF LOOKING is that a moment must not build a",
		"## second full-screen rectangle of its own: a hit that reads the whole screen twice costs twice as",
		"## much and looks wrong wherever the two overlap. A game with no Screen FX layer falls back to this",
		"## pack's own overlay for the two effects it can draw.",
		"##",
		"## ONLY A FOUND LAYER IS KEPT, and a layer that has left the tree is asked for again: a miss costs",
		"## one group lookup, so re-asking on the next beat is cheaper than the mistake of never asking",
		"## again. The layer must be in the group above, which the Screen FX pack's own layer joins as it",
		"## enters the tree - a hand-built post layer joins it in one line to be found the same way.",
		"##",
		"## One that was chosen in Screen FX is the only one asked for, and nothing plays while it is out of the scene.",
		"## @ace_hidden",
		"func _moment_screen_fx() -> CanvasLayer:",
		"\tif is_instance_valid(screen_fx):",
		"\t\treturn screen_fx if screen_fx.is_inside_tree() and screen_fx.has_method(\"pulse_post_effect\") else null",
		"\tif _moment_screen != null and is_instance_valid(_moment_screen) and _moment_screen.is_inside_tree():",
		"\t\treturn _moment_screen",
		"\t_moment_screen = null",
		"\tif not is_inside_tree():",
		"\t\treturn null",
		"\tvar found: Node = get_tree().get_first_node_in_group(POST_STACK_GROUP)",
		"\tif found is CanvasLayer and found.has_method(\"pulse_post_effect\"):",
		"\t\t_moment_screen = found as CanvasLayer",
		"\t\tif not _moment_screen_checked:",
		"\t\t\t_moment_screen_checked = true",
		"\t\t\tvar missing: PackedStringArray = PackedStringArray()",
		"\t\t\tfor method: String in SCREEN_FX_METHODS:",
		"\t\t\t\tif not found.has_method(method):",
		"\t\t\t\t\tmissing.append(method)",
		"\t\t\tif not missing.is_empty():",
		"\t\t\t\tpush_warning(\"Moment: the post stack layer %s has no %s - a step that needs one will not work.\" % [found.name, \", \".join(missing)])",
		"\treturn _moment_screen",
		"",
		"## Says, ONCE PER SCENE, that a step asked for the post stack and this game has none. The three",
		"## steps that reach the screen are the only ones that can want it, and without it a shockwave and a",
		"## hold do nothing at all while a pulse draws only its vignette - each of them silently, which is a",
		"## moment that looks broken and says nothing about why. The sentence names the step and the way out.",
		"## @ace_hidden",
		"func _moment_wants_screen(word: String) -> void:",
		"\tif not _first_time_without_a_screen():",
		"\t\treturn",
		"\tpush_warning((\"Moment: the \\\"%s\\\" step needs a post stack and this scene has none - add the \"",
		"\t\t+ \"Screen FX pack's screen_fx.tscn to the scene, or take the step out of the moment.\") % word)",
		"",
		"## Whether this is the FIRST time in this scene that a step has gone without the post stack -",
		"## true once, then false until the scene changes. Its own function so the once-ness is a value",
		"## that can be asked for, rather than a line in a log somebody has to notice.",
		"## @ace_hidden",
		"func _first_time_without_a_screen() -> bool:",
		"\tvar here: Node = null",
		"\tif is_inside_tree():",
		"\t\there = get_tree().current_scene",
		"\tif _moment_told_screen and _moment_told_scene == here:",
		"\t\treturn false",
		"\t_moment_told_screen = true",
		"\t_moment_told_scene = here",
		"\treturn true",
	])


## The CHROMATIC SHAKE block: the state a running shake keeps, the four questions it answers each
## frame (how far through it is, which way the split points, how big it is right now, is the player
## asking for no flashing), the tick step, and the condition + expression a sheet reads it with.
## Both Juice packs append this verbatim beside their fx overlay block, so the shake behaves the
## same over a 2D camera and over a 3D one.
##
## It is the camera Shake's twin, on the screen instead of the lens: an amount in pixels that either
## falls to nothing over a duration or holds flat and then stops dead, pointed by the SAME noise the
## camera shake wobbles with (so the two read as one hit), and advanced by delta - which the engine
## has already scaled by time, so slow motion glides the split and a hitstop freezes it mid-frame.
## The radial Chromatic Kick's own dial is untouched: the two draw on top of each other.
static func juice_chroma_shake_lines() -> PackedStringArray:
	return PackedStringArray([
		"# --- Chromatic shake: a directional channel split that moves while it lasts ---",
		"",
		"# A shake told which way to",
		"# point keeps that direction, so the noise lands on the AMOUNT instead and the split breathes",
		"# along one line rather than swinging around the screen.",
		"## How much of the peak a fixed-angle shake can lose to the wander.",
		"const CHROMA_SHAKE_WANDER: float = 0.35",
		"",
		"# The Engine meta the whole project keeps the no-flashing answer in - the one the built-in Set",
		"# No Flashing row writes. A game carrying that row needs nothing else: the split comes out half",
		"# as wide and wanders half as fast, which is the same shake without the strobe. This is the",
		"# pack's ONE name for that meta, read by everything here that has to obey it.",
		"## Engine meta key holding the project's no-flashing choice.",
		"const NO_FLASHING_META: StringName = &\"no_flashing\"",
		"",
		"# The magnitude the screen is showing right now, in pixels - what the expression answers with.",
		"## Current strength of the colour-fringe shake.",
		"var _chroma_shake_magnitude: float = 0.0",
		"# The magnitude the gesture was fired at, before falloff, wander and the no-flashing halving.",
		"## Strength the colour-fringe shake started at.",
		"var _chroma_shake_from: float = 0.0",
		"## Seconds the colour-fringe shake lasts.",
		"var _chroma_shake_duration: float = 0.3",
		"## Seconds the colour-fringe shake has run.",
		"var _chroma_shake_elapsed: float = 0.0",
		"# True for the \"constant\" mode: hold the amount flat for the duration, then stop dead.",
		"## True while the colour-fringe shake is held at full strength.",
		"var _chroma_shake_hold: bool = false",
		"# The direction in degrees, or below zero for a direction that wanders with the noise.",
		"## Direction of the fringe in degrees; below 0 lets it wander with the noise.",
		"var _chroma_shake_angle: float = -1.0",
		"# The noise clock, advanced by delta so the wander rides the game's own time - and advanced",
		"# ALREADY SCALED BY THE RATE, which is what lets the rate change mid-shake. Keeping a raw clock",
		"# and multiplying the whole of it by the rate at sampling time would move every past frame's",
		"# sample too, so turning no flashing on would teleport the split to an unrelated direction in",
		"# that one frame: a strobe delivered by the setting that exists to prevent strobing.",
		"## Running phase that drives the colour-fringe shake.",
		"var _chroma_shake_phase: float = 0.0",
		"## True while the colour-fringe shake is running.",
		"var _chroma_shake_active: bool = false",
		"",
		"## Whether this player has asked for no flashing.",
		"## @ace_hidden",
		"func _chroma_shake_quiet() -> bool:",
		"\treturn bool(Engine.get_meta(NO_FLASHING_META, false))",
		"",
		"## How fast the split's direction wanders: the same knob the camera shake scrolls its noise at,",
		"## halved while no flashing is on.",
		"## @ace_hidden",
		"func _chroma_shake_rate() -> float:",
		"\treturn shake_frequency * (0.5 if _chroma_shake_quiet() else 1.0)",
		"",
		"## One sample of the shared noise at the shake's own clock - what makes the split move.",
		"## @ace_hidden",
		"func _chroma_shake_wander() -> float:",
		"\tif _noise == null:",
		"\t\treturn 0.0",
		"\treturn _noise.get_noise_2d(_chroma_shake_phase, 0.0)",
		"",
		"## How much of the shake is left: all of it while a constant one holds, and a straight line down",
		"## to nothing while a reducing one runs.",
		"## @ace_hidden",
		"func _chroma_shake_fade() -> float:",
		"\tif not _chroma_shake_active:",
		"\t\treturn 0.0",
		"\tif _chroma_shake_hold:",
		"\t\treturn 1.0",
		"\treturn clampf(1.0 - _chroma_shake_elapsed / maxf(_chroma_shake_duration, 0.0001), 0.0, 1.0)",
		"",
		"## Which way the split points this frame: the angle it was told, or the shared noise walking it",
		"## around. Without a seeded noise (a shake fired before _ready) it points right rather than",
		"## nowhere, so the effect is still visible.",
		"##",
		"## It is a UNIT direction whichever way it came, because the magnitude beside it is the whole",
		"## promise: 12 pixels asked for is 12 pixels wide on screen, and the expression that answers 12",
		"## is answering about the same split. The noise therefore picks the ANGLE - one full turn per",
		"## unit of noise - rather than the vector. Reading a PAIR of samples as the vector instead would",
		"## hand back a direction shorter than one almost always, and nothing at all in the frames where",
		"## both samples crossed zero together, so the split would quietly be a fraction of what the row",
		"## and the expression both said it was.",
		"## @ace_hidden",
		"func _chroma_shake_direction() -> Vector2:",
		"\tif _chroma_shake_angle >= 0.0:",
		"\t\treturn Vector2.from_angle(deg_to_rad(_chroma_shake_angle))",
		"\tif _noise == null:",
		"\t\treturn Vector2.RIGHT",
		"\treturn Vector2.from_angle(_chroma_shake_wander() * TAU)",
		"",
		"## The magnitude the shake itself is at this frame, in pixels: what was asked for, less the",
		"## falloff spent, less the wander a fixed angle leaves on the amount, halved while no flashing",
		"## is on. The player's effect-strength dial is spent on top of this, where the frame is written.",
		"## @ace_hidden",
		"func _chroma_shake_amount() -> float:",
		"\tvar amount: float = _chroma_shake_from * _chroma_shake_fade()",
		"\tif _chroma_shake_angle >= 0.0:",
		"\t\tamount *= 1.0 - CHROMA_SHAKE_WANDER * absf(_chroma_shake_wander())",
		"\tif _chroma_shake_quiet():",
		"\t\tamount *= 0.5",
		"\treturn amount",
		"",
		"## Writes this frame of the shake onto the overlay shader. The shift is in pixels here and in",
		"## screen fractions there, so it is divided by the viewport - a 12-pixel split is 12 pixels wide",
		"## on every resolution. The magnitude is kept whether or not there is a shader to write to, so",
		"## the expression answers off-tree (and headless) exactly as it does on screen - and it is",
		"## stored AFTER the effect-strength dial, because the expression's promise is to answer with",
		"## the width the screen is showing, not the width the row asked for before the player's",
		"## setting was spent on it.",
		"## @ace_hidden",
		"func _chroma_shake_write() -> void:",
		"\t# The same global dial the camera effects are scaled by, so a player who turned the shake",
		"\t# down turned this down with it.",
		"\tvar effect_strength: float = float(Engine.get_meta(\"effect_strength\", 1.0))",
		"\t_chroma_shake_magnitude = _chroma_shake_amount() * effect_strength",
		"\tif _fx_material == null:",
		"\t\treturn",
		"\tvar span: Vector2 = Vector2(1.0, 1.0)",
		"\tvar vp: Viewport = get_viewport()",
		"\tif vp != null:",
		"\t\tspan = vp.get_visible_rect().size",
		"\tspan = Vector2(maxf(span.x, 1.0), maxf(span.y, 1.0))",
		"\tvar shift: Vector2 = _chroma_shake_direction() * _chroma_shake_magnitude",
		"\t_fx_material.set_shader_parameter(\"chroma_shift\", shift / span)",
		"\t# The falloff is spent ONCE, and it is spent on the shift above. This dial is how far the",
		"\t# shaken taps are mixed in at all, so writing the fade here as well would square the curve:",
		"\t# a reducing shake would be a quarter of itself half way through while the row, the docs and",
		"\t# the expression all promised half. It is a GATE - on while a shake runs, and put back to 0",
		"\t# by Stop Chromatic Shake - which is also what the overlay's visibility check reads it as.",
		"\t_fx_material.set_shader_parameter(\"chroma_intensity\", 1.0)",
		"",
		"## One frame of the shake. The clock is advanced by DELTA, which the engine has already scaled",
		"## by time: slow motion glides the split, a hitstop freezes it mid-frame, and the duration",
		"## stretches with them - the shake belongs to the game's time, not the wall clock. The noise",
		"## clock takes the wander rate on the way in, so a rate that changes mid-shake bends the walk",
		"## from here on rather than moving where the whole walk so far was read from.",
		"## @ace_hidden",
		"func _chroma_shake_step(delta: float) -> void:",
		"\tif not _chroma_shake_active:",
		"\t\treturn",
		"\t_chroma_shake_phase += delta * _chroma_shake_rate()",
		"\t_chroma_shake_elapsed += delta",
		"\tif _chroma_shake_elapsed >= _chroma_shake_duration:",
		"\t\t# A reducing shake has reached nothing and a constant one has held long enough: both end",
		"\t\t# here, the overlay is put back to clean, and the tick parks itself on the next pass.",
		"\t\tstop_chromatic_shake()",
		"\t\treturn",
		"\t_chroma_shake_write()",
		"",
		"## Whether a chromatic shake is running right now - true from the row that fires it until the",
		"## duration is up or Stop Chromatic Shake takes it off.",
		"## @ace_condition",
		"## @ace_name(\"Is Chromatic Shaking\")",
		"func is_chromatic_shaking() -> bool:",
		"\treturn _chroma_shake_active",
		"",
		"## How wide the split is right now, in pixels: the magnitude after the falloff, the wander, the",
		"## no-flashing halving and the player's effect-strength dial - the width the screen is showing,",
		"## not the width the row asked for. Zero when nothing is shaking. Drive a rumble or a HUD wobble",
		"## from it and the whole hit reads as one thing.",
		"## @ace_expression",
		"## @ace_name(\"Chromatic Shake Magnitude\")",
		"func chromatic_shake_magnitude() -> float:",
		"\treturn _chroma_shake_magnitude"
	])


# Shared verb BODIES (the help text stays per-pack; the runtime code is one source). A fix to any of
# these lands once for both Juice packs.
const JUICE_PULSE_VIGNETTE_BODY := "_ensure_fx_overlay()\nif _fx_material == null:\n\treturn\nif _vignette_tween != null and _vignette_tween.is_valid():\n\t_vignette_tween.kill()\n_fx_material.set_shader_parameter(\"vignette_color\", Color(color.r, color.g, color.b, 1.0))\n_fx_material.set_shader_parameter(\"vignette_strength\", clampf(strength, 0.0, 1.0))\n_fx_rect.visible = true\nvar tw: Tween = create_tween()\ntw.tween_property(_fx_material, \"shader_parameter/vignette_strength\", 0.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)\ntw.finished.connect(_fx_update_visibility)\n_vignette_tween = tw"

const JUICE_CHROMATIC_KICK_BODY := "_ensure_fx_overlay()\nif _fx_material == null:\n\treturn\nif _chroma_tween != null and _chroma_tween.is_valid():\n\t_chroma_tween.kill()\n_fx_material.set_shader_parameter(\"chroma_strength\", clampf(strength, 0.0, 1.0))\n_fx_rect.visible = true\nvar tw: Tween = create_tween()\ntw.tween_property(_fx_material, \"shader_parameter/chroma_strength\", 0.0, maxf(seconds, 0.01)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)\ntw.finished.connect(_fx_update_visibility)\n_chroma_tween = tw"

const JUICE_CHROMATIC_SHAKE_BODY := "_ensure_fx_overlay()\n_chroma_shake_from = maxf(magnitude, 0.0)\n_chroma_shake_duration = maxf(duration, 0.01)\n_chroma_shake_hold = mode == \"constant\"\n_chroma_shake_angle = angle_degrees\n# Firing again RESTARTS the shake rather than stacking a second one on it: the same split, from\n# the top. The noise clock deliberately keeps running, so a second hit carries the wander on\n# instead of snapping the split back to where the first one started.\n_chroma_shake_elapsed = 0.0\n_chroma_shake_active = true\nif _fx_rect != null:\n\t_fx_rect.visible = true\n_chroma_shake_write()\nset_process(true)"

const JUICE_STOP_CHROMATIC_SHAKE_BODY := "_chroma_shake_active = false\n_chroma_shake_elapsed = 0.0\n_chroma_shake_magnitude = 0.0\nif _fx_material == null:\n\treturn\n_fx_material.set_shader_parameter(\"chroma_shift\", Vector2.ZERO)\n_fx_material.set_shader_parameter(\"chroma_intensity\", 0.0)\n# Hands the overlay back: it hides itself unless a vignette, a kick or speed lines are still on it.\n_fx_update_visibility()"

## The chromatic shake's frame, as its own tick row. It runs BEFORE the camera mixer in both packs
## because the mixer can return early when there is no camera, and the split is drawn on the screen
## rather than through a lens - it must go on shaking in a scene that has no camera at all.
const JUICE_CHROMA_SHAKE_TICK_BODY := "_chroma_shake_step(delta)"

const JUICE_SET_SPEED_LINES_BODY := "_ensure_fx_overlay()\nif _fx_material == null:\n\treturn\n_fx_material.set_shader_parameter(\"speed_lines\", clampf(intensity, 0.0, 1.0))\n_fx_update_visibility()"

const JUICE_PLAY_SOUND_VARIED_BODY := "_spawn_one_shot(path, 1.0 + randf_range(-pitch_jitter, pitch_jitter), randf_range(-absf(volume_jitter_db), 0.0))"

const JUICE_PLAY_SOUND_INTENSITY_BODY := "var power: float = clampf(intensity, 0.0, 1.0)\n_spawn_one_shot(path, lerpf(0.85, 1.15, power) * (1.0 + randf_range(-0.03, 0.03)), lerpf(-14.0, 0.0, power))"

const JUICE_COUNT_TO_BODY := "var from: float = float(_tickers.get(ticker_name, 0.0))\n_ticker_targets[ticker_name] = target\nvar old_tween: Tween = _ticker_tweens.get(ticker_name, null)\nif old_tween != null and is_instance_valid(old_tween):\n\told_tween.kill()\nvar tw: Tween = create_tween()\ntw.tween_method(func(v: float) -> void: _tickers[ticker_name] = v, from, target, maxf(duration, 0.001)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)\ntw.finished.connect(_finish_ticker.bind(ticker_name))\n_ticker_tweens[ticker_name] = tw"

const JUICE_SET_TICKER_BODY := "var old_tween: Tween = _ticker_tweens.get(ticker_name, null)\nif old_tween != null and is_instance_valid(old_tween):\n\told_tween.kill()\n_tickers[ticker_name] = value\n_ticker_targets[ticker_name] = value"


# ── Why a 2D pack and its 3D twin are two builders ───────────────────────────────────────
# Nine packs ship as a 2D/3D pair (bullet, juice, line_of_sight, move_to, orbit, pin, sine,
# skateboard, traversal_kit). They read like one source and a substitution table away from each
# other, and they are not. Measured over all nine, with Vector2/Node2D/Area2D and the rest of the
# mechanical spellings normalised away first:
#   - 61% of the 3D builders' LINES have a match in their 2D twin, but only 3% of those lines sit
#     in a block that matches WHOLE. An override can only replace a whole piece, so the block is
#     the unit that counts, and 97% of every 3D builder would be override.
#   - 803 of the 1,097 differing lines are CODE, not wording. The 3D twin aims along -Z instead of
#     a rotation angle, carries a third axis, and exposes different verbs: bullet 3D has Launch
#     Forward and an editor preview, bullet 2D has acceleration, an angle of motion and an enable
#     verb, and neither pack has the other's.
#   - move_to is authored entirely as ACE rows under the zero-RawCode budget the suite pins;
#     move_to_3d is not. That pair does not even share an authoring style.
# What the two DO emit identically was already lifted out, in the sections above: the
# light-brightness question, the five shader effects, and the Juice overlay with its verb bodies.
# What is left in each pair is the part that genuinely differs, so a transposition engine plus a
# per-pack override file would buy nothing. Costed on the closest pair, line_of_sight, where 86%
# of lines match: its 3D builder falls from 92 lines to about 38, its 2D builder gains a seam, and
# the engine costs 60 or more - a NET GAIN of lines, on the best pair in the set. Single-source a
# block the two packs emit identically, the way the sections above do. Do not derive the pair.


# ── Pack source folders: the behaviour code as REAL GDScript ─────────────────────────────
# A pack's behaviour code used to be authored as quoted, backslash-escaped string literals inside
# its builder: no syntax highlighting, no parse checking, no breakpoints, and an escaped quote
# between the author and every line they wrote. The code now lives in real `.gd` files under
# `tools/pack_builders/src/<pack>/`, and a builder names the pieces it wants instead of quoting
# them.
#
# THE RULES OF A SOURCE FILE, in full. There are two kinds of piece, and both are ordinary GDScript:
#   - `#region <name>` ... `#endregion` around TOP-LEVEL code marks one piece: the exports, signals
#     and helpers a pack emits verbatim. The piece is the lines between the markers, with the
#     opening marker's own indentation removed from each of them.
#   - A top-level `func <name>(...):` that is not inside a region is a piece too: its BODY, dedented
#     by one tab, named after the function. That is how a statement body - an event body, a verb
#     body - stays real GDScript, with a signature the editor resolves its parameters against,
#     rather than a quoted fragment nothing can check. Trailing blank lines are trimmed, so a piece
#     ends where its code ends.
#   - Everything else outside a region is scaffolding: the `extends`, and the members the pack
#     declares for itself at build time (its host, its Inspector variables). Scaffolding is what
#     lets the editor check the file; it never reaches the pack. A `static func` is scaffolding
#     too - only a plain `func` at column 0 opens a piece - so a helper the pack is meant to emit
#     goes in a region, not in a static.
#   - A FUNC PIECE ENDS AT THE FIRST LINE THAT IS NOT BLANK AND NOT INDENTED, which is how the
#     body knows where it stops - and which means a `#` comment written at COLUMN 0 inside a body
#     ends the piece there, with the rest of that body becoming scaffolding nobody emits. Comment
#     a body's lines at the body's own indentation. The same rule makes a space-indented line
#     (rather than a tab-indented one) end a piece, which is one more reason this tree is tabs.
#   - Piece names are unique across the whole folder. A folder may hold several files (one per part
#     of a large pack); they are read in sorted order, so a build is deterministic.
#   - Regions may NOT nest.
#
# The pieces are assembled by the same makers a builder always used and published through the same
# save_pack, so a converted builder emits byte-identical bytes - which is what the pack drift gate
# (tools/audit_addons.gd) checks on every build.
const SOURCE_ROOT := "res://tools/pack_builders/src"

# Everything wrong with the folder the last `_read_pieces` walked, in the order it was found: a
# folder that is not there, a file that could not be read, a duplicate piece name, a region nobody
# closed. Reset by that call and carried onto the PackSource it opened, so a build FAILS on it
# rather than printing an error and writing the pack anyway.
static var _read_problems: PackedStringArray = PackedStringArray()


# One problem with a source folder: pushed as an engine error so it is visible where errors are, and
# kept so the build's exit code can be made of it.
static func _source_problem(message: String) -> void:
	push_error(message)
	_read_problems.append(message)



## Everything about a pack that its source folder cannot carry: the facts the SHEET holds rather
## than the code does. One typed field per fact and one setter per fact, because the shape this
## replaced was a dictionary of magic strings - `{"behaviour": true}` built a pack that was not a
## behavior, silently and with no error, because nothing rejected a key nobody knew.
##
## Every setter returns the manifest, so a pack declares itself in one expression:
##
##   Lib.manifest().behavior().category("Wrap").tags(["movement", "screen"])
##
## A pack that declares none of this passes no manifest at all.
class PackManifest extends RefCounted:

	## A behavior pack: it attaches to a host and gets its `_enter_tree`.
	var is_behavior: bool = false

	## The autoload name, for a pack that ships as one. Non-empty also turns autoload_mode on.
	var autoload_name: String = ""

	## The pack's own category in the Add Behavior list.
	var addon_category: String = ""

	## The picker category new verbs default to. Empty means the Add Behavior category.
	var picker_category: String = ""

	## The pack's search tags.
	var search_tags: PackedStringArray = PackedStringArray()

	## The pack's own version. 1.0.0 is the floor; empty leaves the sheet's default.
	var addon_version: String = ""

	## The Inspector variables, in DECLARATION ORDER - which is emission order, so it is part of
	## the shipped pack rather than a private detail.
	var inspector_variables: Dictionary = {}

	## How the pack exposes its verbs wholesale, set by `expose_all_verbs`/`_on_a_node` rather
	## than by writing the mode's own spelling at a call site.
	var expose_all_mode: String = ""

	## Declares a behavior pack.
	func behavior() -> PackManifest:
		is_behavior = true
		return self

	## Declares the pack an autoload under this name.
	func autoload(singleton_name: String) -> PackManifest:
		autoload_name = singleton_name
		return self

	## Sets the Add Behavior category (and, unless `verb_category` says otherwise, the picker
	## category its verbs default to).
	func category(name: String) -> PackManifest:
		addon_category = name
		return self

	## Sets the picker category new verbs default to, for a pack whose verbs shelve somewhere
	## other than its own Add Behavior category.
	func verb_category(name: String) -> PackManifest:
		picker_category = name
		return self

	## Sets the pack's search tags.
	func tags(names: PackedStringArray) -> PackManifest:
		search_tags = names
		return self

	## Sets the pack's own version.
	func version(number: String) -> PackManifest:
		addon_version = number
		return self

	## Sets the Inspector variables, in declaration order.
	func variables(declared: Dictionary) -> PackManifest:
		inspector_variables = declared
		return self

	## Exposes every function of the pack as vocabulary.
	func expose_all_verbs() -> PackManifest:
		expose_all_mode = "all"
		return self

	## Exposes every function of the pack as vocabulary, each one scoped to a picked node.
	func expose_all_verbs_on_a_node() -> PackManifest:
		expose_all_mode = "node"
		return self


## A mover whose Stepping sweep asks the physics space: with Stepping on, the frame tick hands the
## whole step over to the physics tick. The space can only be read there once a project runs physics
## on its own thread, and the motion goes with the question, or a shot could cross a wall between the
## two. With Stepping off nothing changes. Set Processing stays the one on/off switch of the mover:
## the physics tick parks itself when the mover is stopped or Stepping is off.
const STEPPING_HANDOVER: PackedStringArray = [
	"# Stepping asks the physics space, which can only be read during the physics tick, so the whole",
	"# step (motion and question together) runs there.",
	"if stepping and is_inside_tree() and not Engine.is_in_physics_frame():",
	"\tset_physics_process(true)",
	"\treturn",
]


## The physics tick of a mover whose frame tick starts with STEPPING_HANDOVER.
static func stepping_physics_tick() -> EventRow:
	var tick: EventRow = EventRow.new()
	tick.trigger_provider_id = "Core"
	tick.trigger_id = "OnPhysicsProcess"
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(PackedStringArray([
		"if not stepping or not is_processing():",
		"\tset_physics_process(false)",
		"\treturn",
		"_process(delta)"
	]))
	tick.actions.append(body)
	return tick


## One pack's source folder, read once, plus the sheet being assembled from it. A builder gets one
## from `Lib.pack_from_source(...)`, names the pieces it wants in the order the pack declares them,
## and finishes with `Lib.publish(...)`.
class PackSource extends RefCounted:

	## The sheet being assembled. A builder may set anything on it directly; the makers below are
	## the shapes every pack shares.
	var sheet: EventSheetResource = null

	## The picker category new verbs get when `verb`/`condition`/`expression` is not given one.
	var verb_category: String = ""

	# Piece name -> the piece's text, dedented. Filled once, when the folder is read.
	var _pieces: Dictionary = {}

	# The folder these pieces came from, named in every error so a typo says where to look.
	var _dir: String = ""

	# Everything that went wrong assembling this pack: the folder's own problems, plus every piece
	# asked for by a name the folder does not hold. `publish` refuses on a non-empty one.
	var _problems: PackedStringArray = PackedStringArray()

	## The piece named `piece_name`, as the pack will emit it.
	##
	## A MISTYPED NAME FAILS THE BUILD. It used to push an error and return "", and the caller
	## appended that empty string as a row: the pack was written, `save_pack` returned true, the
	## build's exit code was 0, and the only thing that noticed was the drift gate - which can only
	## notice for a pack that is already committed. A NEW pack with a hole in it shipped green.
	func code(piece_name: String) -> String:
		if not _pieces.has(piece_name):
			var message: String = "pack source %s has no piece named '%s' (it has: %s)" % [
				_dir, piece_name, ", ".join(piece_names())]
			push_error(message)
			_problems.append(message)
			return ""
		return str(_pieces[piece_name])

	## Everything that went wrong assembling this pack, in the order it was found. Empty is a pack
	## that may be published.
	func problems() -> PackedStringArray:
		return _problems

	## Whether the folder holds a piece by that name.
	func has(piece_name: String) -> bool:
		return _pieces.has(piece_name)

	## Every piece name the folder holds, sorted - the list an error message prints.
	func piece_names() -> PackedStringArray:
		var names: PackedStringArray = PackedStringArray(_pieces.keys())
		names.sort()
		return names

	## Appends a prose comment row - the pack's "what this is" note. Prose rather than code, so it
	## stays in the builder instead of moving to a source file.
	func note(text: String) -> void:
		var comment: CommentRow = CommentRow.new()
		comment.text = text
		sheet.events.append(comment)

	## Appends one piece of top-level code (exports, signals, private helpers) as its own row.
	func block(piece_name: String) -> void:
		var row: RawCodeRow = RawCodeRow.new()
		row.code = code(piece_name)
		sheet.events.append(row)

	## Appends the piece as the body of the host's `_ready`.
	func on_ready(piece_name: String = "_ready") -> void:
		_trigger("OnReady", piece_name)

	## Appends the piece as the body of the host's `_process`.
	func on_process(piece_name: String = "_process") -> void:
		_trigger("OnProcess", piece_name)

	## Appends the piece as the body of the host's `_physics_process`.
	func on_physics_process(piece_name: String = "_physics_process") -> void:
		_trigger("OnPhysicsProcess", piece_name)

	## Appends the piece as the body of the host's `_exit_tree`.
	func on_tree_exiting(piece_name: String = "_exit_tree") -> void:
		_trigger("OnTreeExiting", piece_name)

	## Appends an exposed void verb - an Action in the picker - whose body is the piece named after
	## the function. `params` is the `[[id, type_name], ...]` list the picker builds its row from.
	func verb(function_name: String, display_name: String, description: String, params: Array, category: String = "") -> void:
		sheet.functions.append(_exposed(function_name, display_name, description, params, category))

	## Appends an exposed bool verb - a Condition in the picker.
	func condition(function_name: String, display_name: String, description: String, params: Array, category: String = "") -> void:
		var fn: EventFunction = _exposed(function_name, display_name, description, params, category)
		fn.return_type = TYPE_BOOL
		sheet.functions.append(fn)

	## Appends an exposed value-returning verb - an Expression - with the given return type
	## (TYPE_FLOAT / TYPE_INT / TYPE_STRING / TYPE_ARRAY / TYPE_VECTOR2 ...; TYPE_MAX is Variant).
	## `params` is the `[[id, type_name], ...]` list every maker in this library takes - the one
	## shape the whole pack-builder tree shares, so it stays that shape here too.
	func expression(function_name: String, display_name: String, description: String, params: Array, ret: Variant.Type, category: String = "") -> void:
		var fn: EventFunction = _exposed(function_name, display_name, description, params, category)
		fn.return_type = ret
		sheet.functions.append(fn)

	## Appends an exposed verb that returns an OBJECT of a named class - a Texture2D, a Node, a
	## Resource. Godot's TYPE_* numbers only reach as far as "an object"; the class is the name.
	func object_expression(function_name: String, display_name: String, description: String, params: Array, returns_class: String, category: String = "") -> void:
		var fn: EventFunction = _exposed(function_name, display_name, description, params, category)
		fn.return_type = TYPE_MAX
		fn.return_type_name = returns_class
		sheet.functions.append(fn)

	# One engine-callback event row carrying one piece as its whole body.
	func _trigger(trigger_id: String, piece_name: String) -> void:
		var row: EventRow = EventRow.new()
		row.trigger_provider_id = "Core"
		row.trigger_id = trigger_id
		var body: RawCodeRow = RawCodeRow.new()
		body.code = code(piece_name)
		row.actions.append(body)
		sheet.events.append(row)

	# The shared exposed-function shape; the body is always the piece named after the function.
	#
	# A `params` row's optional THIRD entry is that parameter's own help, the same third entry every
	# other maker in this library takes. It is what the compiler reads before it writes an
	# `## @ace_param(...)` line, so without it the parameter ships no help AND no starting value. A
	# starting value that IS set says its kind on `parameter.default_spelling`: "word" for text your
	# template's own quotes receive (and the only spelling that can say EMPTY), "code" for GDScript
	# an unquoted slot receives verbatim, empty for the shorthand a number or a bare word wants.
	# Neither has a slot on a `params` row: set both on the ACEParam of the function this hands back.
	func _exposed(function_name: String, display_name: String, description: String, params: Array, category: String) -> EventFunction:
		var event_function: EventFunction = EventFunction.new()
		event_function.function_name = function_name
		event_function.expose_as_ace = true
		event_function.ace_display_name = display_name
		event_function.ace_category = verb_category if category.is_empty() else category
		event_function.description = description
		for param_pair: Array in params:
			var parameter: ACEParam = ACEParam.new()
			parameter.id = str(param_pair[0])
			parameter.type_name = str(param_pair[1])
			if param_pair.size() > 2:
				parameter.description = str(param_pair[2])
			event_function.params.append(parameter)
		var body_row: RawCodeRow = RawCodeRow.new()
		body_row.code = code(function_name)
		event_function.events.append(body_row)
		return event_function


## Compiles and writes a pack assembled from a source folder, exactly as a string-array builder
## always did - the same `save_pack`, so the bytes are the bytes. It is a static beside the class
## rather than a method on it because an inner class cannot reach its own file's statics.
## The bytes, and NOT the bytes of a pack with a hole in it: a folder that could not be read or a
## piece asked for by a name it does not hold refuses here, so the build that called it fails
## instead of writing a pack whose body is an empty string.
static func publish(opened: PackSource, base_path: String, icon_path: String = BEHAVIOR_ICON) -> bool:
	var problems: PackedStringArray = opened.problems()
	if not problems.is_empty():
		push_error("pack %s is not published: %d problem(s) assembling it - %s" % [
			base_path, problems.size(), problems[0]])
		return false
	return save_pack(opened.sheet, base_path, icon_path)


## Opens a pack's source folder and starts the sheet assembled from it.
##
##   source_dir   the folder's own name under `tools/pack_builders/src/` (e.g. "wrap")
##   host_class   the class the behaviour attaches to ("Node2D"), or the sheet's own base
##   pack_class   the `class_name` the pack ships as ("WrapBehavior")
##   description  the sheet's class description - the sentence the Add Behavior list reads
##   manifest     everything a source file cannot carry, declared by name on `Lib.manifest()`;
##                a pack that declares none of it passes nothing
##
## The returned PackSource carries the sheet: a builder adds the pack's rows and verbs to it, in
## the order the pack declares them, and finishes with `Lib.publish(src, base_path)`.
static func pack_from_source(source_dir: String, host_class: String, pack_class: String, description: String, manifest: PackManifest = null) -> PackSource:
	var declared: PackManifest = PackManifest.new() if manifest == null else manifest
	var opened: PackSource = PackSource.new()
	opened._dir = SOURCE_ROOT.path_join(source_dir)
	opened._pieces = _read_pieces(opened._dir)
	opened._problems = _read_problems.duplicate()
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = host_class
	sheet.custom_class_name = pack_class
	sheet.class_description = description
	if declared.is_behavior:
		sheet.behavior_mode = true
	if not declared.autoload_name.is_empty():
		sheet.autoload_mode = true
		sheet.autoload_name = declared.autoload_name
	if not declared.addon_category.is_empty():
		sheet.addon_category = declared.addon_category
	if not declared.search_tags.is_empty():
		sheet.addon_tags = declared.search_tags
	if not declared.addon_version.is_empty():
		sheet.addon_version = declared.addon_version
	if not declared.inspector_variables.is_empty():
		sheet.variables = declared.inspector_variables
	if not declared.expose_all_mode.is_empty():
		sheet.ace_expose_all_mode = declared.expose_all_mode
	opened.sheet = sheet
	opened.verb_category = declared.addon_category if declared.picker_category.is_empty() else declared.picker_category
	return opened


## A fresh, empty manifest for a builder to declare its pack on. Every setter returns it, so the
## whole declaration is one expression at the call site.
static func manifest() -> PackManifest:
	return PackManifest.new()


## Ships a pack's COMPANION FILES: the files a pack needs beside its script that are not GDScript at
## all - a `.gdshader`, a `.glsl`, a `.tscn`. They are authored in the pack's own source folder,
## where they are highlighted and (for a shader) parse-checked on import, and copied here to the
## folder the pack itself is written into, so a shipped pack folder is self-contained.
##
## THE COPY IS THE BUILD, so it obeys the same two rules the pack's own bytes do: it follows
## `output_override_dir` (a gate rebuilding into a temporary folder gets the companions there too,
## rather than writing into the repository behind the gate's back), and it is byte-stable - a file
## whose bytes already match is left alone, so a second build changes nothing and `git status` after
## one is empty.
##
## `extensions` names what to copy, without the dot, so a folder may hold both the source `.gd` the
## pieces come from (never shipped) and the companions that are.
##
## `class_names` maps a companion script to the class name it ships under, written on the line after its
## `@tool`. The name is added in the COPY and never in the source: the source folder sits inside the
## project, so a class name there would be a second script with the same name, and Godot keeps one per name.
##
## `uids` is {file name: "uid://..."} for a resource file a user picks in the Inspector. Godot's Quick Load lists no
## resource without a uid, and the source file cannot hold it: two files of one project may not share one.
static func ship_files(source_dir: String, base_path: String, extensions: PackedStringArray, class_names: Dictionary = {}, uids: Dictionary = {}) -> bool:
	var from_dir: String = SOURCE_ROOT.path_join(source_dir)
	var into_dir: String = base_path.get_base_dir()
	if not output_override_dir.is_empty():
		into_dir = output_override_dir
	var reader: DirAccess = DirAccess.open(from_dir)
	if reader == null:
		push_error("pack source folder %s does not exist, so its companion files cannot ship" % from_dir)
		return false
	if DirAccess.make_dir_recursive_absolute(into_dir) != OK and not DirAccess.dir_exists_absolute(into_dir):
		push_error("companion files cannot be written to %s" % into_dir)
		return false
	var names: PackedStringArray = PackedStringArray()
	for entry: String in reader.get_files():
		if extensions.has(entry.get_extension()):
			names.append(entry)
	names.sort()
	if names.is_empty():
		push_error("pack source folder %s holds no companion file with one of these extensions: %s" % [
			from_dir, ", ".join(extensions)])
		return false
	for file_name: String in names:
		var text: String = FileAccess.get_file_as_string(from_dir.path_join(file_name))
		if class_names.has(file_name):
			if not text.contains("
@tool
"):
				push_error("companion script %s has no @tool line to put its class name under" % file_name)
				return false
			var tool_at: int = text.find("
@tool
") + "
@tool
".length()
			text = text.substr(0, tool_at) + "class_name %s
" % str(class_names[file_name]) + text.substr(tool_at)
		if uids.has(file_name):
			text = text.replace(" format=3]", " format=3 uid=\"%s\"]" % str(uids[file_name]))
		var into_path: String = into_dir.path_join(file_name)
		if FileAccess.file_exists(into_path) and FileAccess.get_file_as_string(into_path) == text:
			continue
		var handle: FileAccess = FileAccess.open(into_path, FileAccess.WRITE)
		if handle == null:
			push_error("companion file %s could not be written" % into_path)
			return false
		handle.store_string(text)
	print("[build_sample_behaviors] shipped %d companion file(s) beside %s" % [
		names.size(), base_path.get_file()])
	return true


# Every piece in every `.gd` of one source folder, read in sorted file order so a build is
# deterministic. A duplicate piece name is an error rather than a silent last-one-wins, because the
# two pieces would be indistinguishable at the call site that asks for one of them.
static func _read_pieces(dir_path: String) -> Dictionary:
	_read_problems = PackedStringArray()
	var pieces: Dictionary = {}
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		_source_problem("pack source folder %s does not exist" % dir_path)
		return pieces
	var file_names: PackedStringArray = PackedStringArray()
	for entry: String in dir.get_files():
		if entry.get_extension() == "gd":
			file_names.append(entry)
	file_names.sort()
	for file_name: String in file_names:
		_read_file_pieces(dir_path.path_join(file_name), pieces)
	return pieces


# The pieces of one file, by the two rules written at the top of this section: a `#region` pair
# around top-level code, and the body of any top-level `func` outside every region.
static func _read_file_pieces(file_path: String, pieces: Dictionary) -> void:
	var text: String = FileAccess.get_file_as_string(file_path)
	if text.is_empty():
		_source_problem("pack source file %s is empty or unreadable" % file_path)
		return
	var open_name: String = ""
	var open_indent: String = ""
	var in_function: bool = false
	var collected: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var trimmed: String = line.strip_edges()
		if not open_name.is_empty() and not in_function:
			if trimmed == "#endregion":
				_store_piece(file_path, pieces, open_name, collected, false)
				open_name = ""
			elif line.begins_with(open_indent):
				collected.append(line.substr(open_indent.length()))
			else:
				collected.append(line.lstrip("\t "))
			continue
		if in_function:
			if line.is_empty() or line.begins_with("\t"):
				collected.append(line.substr(1) if line.begins_with("\t") else line)
				continue
			_store_piece(file_path, pieces, open_name, collected, true)
			open_name = ""
			in_function = false
		if trimmed == "#region":
			_source_problem("pack source %s: a #region with no name cannot be asked for by name" % file_path)
			return
		if trimmed.begins_with("#region "):
			open_name = trimmed.substr(8).strip_edges()
			open_indent = line.substr(0, line.length() - line.lstrip("\t ").length())
			collected = PackedStringArray()
			continue
		if line.begins_with("func "):
			if not line.ends_with(":"):
				_source_problem("pack source %s: '%s' spreads its signature over more than one line" % [
					file_path, trimmed])
				return
			var paren: int = line.find("(")
			if paren < 0:
				_source_problem("pack source %s: '%s' is a func line with no parameter list" % [file_path, trimmed])
				return
			open_name = line.substr(5, paren - 5).strip_edges()
			in_function = true
			collected = PackedStringArray()
	if in_function:
		_store_piece(file_path, pieces, open_name, collected, true)
	elif not open_name.is_empty():
		_source_problem("pack source %s: region '%s' is never closed" % [file_path, open_name])


# One finished piece. A function body loses its trailing blank lines - the ones separating it from
# whatever comes next in the source file, which are the file's punctuation and not the pack's.
static func _store_piece(file_path: String, pieces: Dictionary, piece_name: String, collected: PackedStringArray, trim_tail: bool) -> void:
	if pieces.has(piece_name):
		_source_problem("pack source %s: a second piece is also named '%s'" % [file_path, piece_name])
		return
	var lines: PackedStringArray = collected
	if trim_tail:
		while lines.size() > 0 and lines[lines.size() - 1].strip_edges().is_empty():
			lines.remove_at(lines.size() - 1)
	pieces[piece_name] = "\n".join(lines)
