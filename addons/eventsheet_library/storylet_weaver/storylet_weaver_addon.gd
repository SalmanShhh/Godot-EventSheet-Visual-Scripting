# @ace_tags(narrative, storylet)
# @ace_category("Storylets")
# @ace_version(1.3.0)
@icon("res://eventsheet_addons/storylet_weaver/icon.svg")
class_name StoryletsAddon
extends Node
## A quality-based narrative engine, shipped as the Storylets autoload singleton. Register many small storylets that each carry their own requirements, then call Draw to get the best eligible one - adding a story beat is one more storylet, not surgery on a giant if/else web.

# @ace_trigger
# @ace_name("On Storylet Drawn")
# @ace_category("Storylets")
signal on_storylet_drawn
# @ace_trigger
# @ace_name("On Choice Made")
# @ace_category("Storylets")
signal on_choice_made
# @ace_trigger
# @ace_name("On None Available")
# @ace_category("Storylets")
signal on_none_available

# --- Choices (the words the choice parameters take; saved scenes keep them) ---
## =  equal to.
const OP := "="
## Set to.
const OP_SET := "set"
## Increment by.
const OP_INC := "inc"
## Decrement by.
const OP_DEC := "dec"
## Toggle (0/1).
const OP_TOGGLE := "toggle"
## Delete key.
const OP_DELETE := "delete"
## was NOT drawn recently.
const MODE_NOT_RECENT := "not_recent"
## was drawn recently.
const MODE_RECENT := "recent"

## One rule a storylet or a choice needs: a comparison against a quality, a chance gate or a recency gate.
class StoryRequirement extends RefCounted:
	## The quality the rule reads; unused by a chance or recency gate.
	var key: String = ""
	## The comparison: = != > >= < <=, or chance, recent, not_recent.
	var op: String = ""
	## What the quality is compared with: a number, a text, or the name of another quality when value_key is on.
	var value: Variant = null
	## True when value names another quality to compare against.
	var value_key: bool = false

## One quality change a storylet makes when drawn, or a choice makes when picked.
class StoryEffect extends RefCounted:
	## What it does to the quality: set, inc, dec, toggle or delete.
	var op: String = "set"
	## The quality it changes.
	var key: String = ""
	## The amount or the new value.
	var value: Variant = 0

## One choice the player can pick on a storylet.
class StoryChoice extends RefCounted:
	## The id Choose picks it by.
	var id: String = ""
	## The label the game shows.
	var text: String = ""
	## Rules that must pass for the choice to be offered.
	var reqs: Array[StoryRequirement] = []
	## Quality changes made when it is picked.
	var effects: Array[StoryEffect] = []

## One storylet: its text, how it is weighed and limited, its rules, its choices and its effects.
class StoryletRecord extends RefCounted:
	## The title the game shows.
	var title: String = ""
	## The body text the game shows.
	var body: String = ""
	## How strongly it is preferred when several are eligible.
	var weight: float = 1.0
	## Seconds it stays ineligible after it plays; 0 for none.
	var cooldown: float = 0.0
	## How many times it may ever play; -1 for no limit.
	var max_plays: float = -1.0
	## Rules that must all pass for it to be eligible.
	var reqs: Array[StoryRequirement] = []
	## The choices the player can pick.
	var choices: Array[StoryChoice] = []
	## Quality changes made when it is drawn.
	var effects: Array[StoryEffect] = []
	## Free key-value payload the game reads back (a speaker, a portrait); the engine never reads it.
	var meta: Dictionary = {}

## Every storylet loaded, by id.
var _lib: Dictionary = {}
# Flat quality store (the mirror of game state the requirements read).
## Qualities the player has, by name, which storylets are chosen by.
var _qualities: Dictionary = {}
## How many times each storylet has been played.
var _plays: Dictionary = {}
## When each storylet was last played, for its cooldown.
var _last_played: Dictionary = {}
# Ids in the order they were drawn (most recent LAST) - the recency requirement reads this.
## Storylet ids in the order they were offered.
var _selection_order: Array = []
## Storylets the player qualifies for right now.
var _available: Array = []
## Id of the storylet being played now.
var _active: String = ""
## Id of the storylet picked from the available ones.
var _chosen: String = ""
# Internal monotonic clock (seconds), ticked in _process so cooldowns need no wiring.
## Seconds since the weaver started, used for cooldowns.
var _clock: float = 0.0
## True when picks use the shared random generator instead of the weaver's own.
var _use_shared: bool = false
func _story(id: String) -> StoryletRecord:
	if not _lib.has(id):
		_lib[id] = StoryletRecord.new()
	return _lib[id]
# The draft choice with this id on a storylet, or null. READ-ONLY: it must not create the
# storylet (a missing id simply yields no choice), so the loader and the forecast expressions never
# conjure a phantom storylet from an unknown reference - unlike _story(), which auto-vivifies.
func _choice(id: String, choice_id: String) -> StoryChoice:
	var story: StoryletRecord = _lib.get(id, null) as StoryletRecord
	if story == null:
		return null
	for c: StoryChoice in story.choices:
		if c.id == choice_id:
			return c
	return null
# The active storylet's choices that pass their requirements, in order.
func _active_choices() -> Array[StoryChoice]:
	if not _lib.has(_active):
		return []
	var out: Array[StoryChoice] = []
	for c: StoryChoice in _lib[_active].choices:
		if _choice_ok(c, _active):
			out.append(c)
	return out
## The op words of a rule, in the order of StoryletRule.StoryletRuleKind; they are the words the older grids used, so one loader reads both forms.
const _RULE_WORDS: PackedStringArray = ["gte", "gt", "lte", "lt", "eq", "neq", "chance", "recent", "not_recent"]
## The op words of a change, in the order of StoryletChange.StoryletChangeKind.
const _CHANGE_WORDS: PackedStringArray = ["set", "inc", "dec", "toggle", "delete"]
# Turns one Requirements-grid row into a requirement the eligibility check understands -
# a comparison (optionally key-vs-key), a chance gate, or a recency gate.
func _req_from_row(row: Dictionary) -> StoryRequirement:
	var op: String = str(_cell(row, "op", "gte"))
	var req: StoryRequirement = StoryRequirement.new()
	match op:
		"chance":
			req.op = "chance"
			req.value = _num(_cell(row, "value", 0))
			return req
		"recent", "not_recent":
			req.op = op
			req.value = int(_num(_cell(row, "value", 0)))
			return req
	req.key = str(_cell(row, "key", ""))
	req.op = _op_symbol(op)
	req.value = _norm_value(_cell(row, "value", ""))
	req.value_key = bool(_cell(row, "value_is_key", false))
	return req
# Turns one Effects-grid row into an effect.
func _effect_from_row(row: Dictionary) -> StoryEffect:
	var eff: StoryEffect = StoryEffect.new()
	eff.op = str(_cell(row, "op", "set"))
	eff.key = str(_cell(row, "key", ""))
	eff.value = _norm_value(_cell(row, "value", ""))
	return eff

func _process(delta: float) -> void:
	_clock += delta

# @ace_action
# @ace_featured
# @ace_name("Define Storylet")
# @ace_description("Registers (or replaces) a storylet: an id plus the title + body text your game shows.")
# @ace_display_template("Define storylet [b]{id}[/b] titled [b]{title}[/b]")
# @ace_codegen_template("Storylets.define_storylet({id}, {title}, {body})")
func define_storylet(id: String, title: String, body: String) -> void:
	_lib[id] = StoryletRecord.new()
	_lib[id].title = title
	_lib[id].body = body

# @ace_action
# @ace_name("Set Storylet Weight")
# @ace_description("How strongly this storylet is preferred when several are eligible (higher = picked first / likelier).")
# @ace_codegen_template("Storylets.set_storylet_weight({id}, {weight})")
func set_storylet_weight(id: String, weight: float) -> void:
	_story(id).weight = maxf(weight, 0.0)

# @ace_action
# @ace_name("Set Storylet Cooldown")
# @ace_description("Seconds this storylet is ineligible after it plays (0 = no cooldown).")
# @ace_codegen_template("Storylets.set_storylet_cooldown({id}, {seconds})")
func set_storylet_cooldown(id: String, seconds: float) -> void:
	_story(id).cooldown = maxf(seconds, 0.0)

# @ace_action
# @ace_name("Set Max Plays")
# @ace_description("How many times it may ever play (-1 = unlimited, 1 = a one-shot).")
# @ace_codegen_template("Storylets.set_storylet_max_plays({id}, {max_plays})")
func set_storylet_max_plays(id: String, max_plays: float) -> void:
	_story(id).max_plays = max_plays

# @ace_action
# @ace_name("Add Requirement")
# @ace_description("A rule this storylet needs to be eligible, e.g. quality "courage" >= 3. A missing quality counts as 0 (or ""). The words for op are the constants OP, OP, OP, OP, OP, OP.")
# @ace_param_options(op "="==  equal to, "!="=≠  not equal to, <=<  less than, "<="=≤  at most, >=>  greater than, ">="=≥  at least)
# @ace_codegen_template("Storylets.add_requirement({id}, {quality_key}, "{op}", {value})")
func add_requirement(id: String, quality_key: String, op: String, value: Variant) -> void:
	var req: StoryRequirement = StoryRequirement.new()
	req.key = quality_key
	req.op = op
	req.value = value
	_story(id).reqs.append(req)

# @ace_action
# @ace_name("Add Choice")
# @ace_description("Adds a labelled choice the player can pick on this storylet (resolve it with Choose).")
# @ace_codegen_template("Storylets.add_choice({id}, {choice_id}, {text})")
func add_choice(id: String, choice_id: String, text: String) -> void:
	var choice: StoryChoice = StoryChoice.new()
	choice.id = choice_id
	choice.text = text
	_story(id).choices.append(choice)

# @ace_action
# @ace_name("Add Choice Requirement")
# @ace_description("A rule that must pass for this choice to be OFFERED, e.g. quality "gold" >= 10. Choices whose rules fail are hidden. Add the choice first with Add Choice. The words for op are the constants OP, OP, OP, OP, OP, OP.")
# @ace_param_options(op "="==  equal to, "!="=≠  not equal to, <=<  less than, "<="=≤  at most, >=>  greater than, ">="=≥  at least)
# @ace_codegen_template("Storylets.add_choice_requirement({id}, {choice_id}, {quality_key}, "{op}", {value})")
func add_choice_requirement(id: String, choice_id: String, quality_key: String, op: String, value: Variant) -> void:
	var c: StoryChoice = _choice(id, choice_id)
	if c != null:
		var req: StoryRequirement = StoryRequirement.new()
		req.key = quality_key
		req.op = op
		req.value = value
		c.reqs.append(req)

# @ace_action
# @ace_name("Add Choice Effect")
# @ace_description("A quality change applied automatically when this choice is picked - so a choice carries its own consequence instead of a per-choice branch. Add the choice first with Add Choice. The words for op are the constants OP_SET, OP_INC, OP_DEC, OP_TOGGLE, OP_DELETE.")
# @ace_param_options(op set=Set to, inc=Increment by, dec=Decrement by, toggle=Toggle (0/1), delete=Delete key)
# @ace_codegen_template("Storylets.add_choice_effect({id}, {choice_id}, "{op}", {key}, {value})")
func add_choice_effect(id: String, choice_id: String, op: String, key: String, value: Variant) -> void:
	var c: StoryChoice = _choice(id, choice_id)
	if c != null:
		var eff: StoryEffect = StoryEffect.new()
		eff.op = op
		eff.key = key
		eff.value = value
		c.effects.append(eff)

# @ace_action
# @ace_name("Add Effect")
# @ace_description("A quality change applied automatically when this storylet is DRAWN - so a beat carries its own consequence. Define the storylet first. The words for op are the constants OP_SET, OP_INC, OP_DEC, OP_TOGGLE, OP_DELETE.")
# @ace_param_options(op set=Set to, inc=Increment by, dec=Decrement by, toggle=Toggle (0/1), delete=Delete key)
# @ace_codegen_template("Storylets.add_effect({id}, "{op}", {key}, {value})")
func add_effect(id: String, op: String, key: String, value: Variant) -> void:
	var eff: StoryEffect = StoryEffect.new()
	eff.op = op
	eff.key = key
	eff.value = value
	_story(id).effects.append(eff)

# @ace_action
# @ace_name("Add Meta")
# @ace_description("Attaches an arbitrary key-value to a storylet (a speaker, a portrait, a sound). Read it back with Active Meta / Storylet Meta - the engine never interprets it.")
# @ace_codegen_template("Storylets.add_meta({id}, {key}, {value})")
func add_meta(id: String, key: String, value: Variant) -> void:
	_story(id).meta[key] = value

# @ace_action
# @ace_name("Add Requirement (Key vs Key)")
# @ace_description("A rule comparing one quality against ANOTHER quality's value, e.g. gold >= price - so a storylet reacts to a relationship between stats without hard-coding the number. The words for op are the constants OP, OP, OP, OP, OP, OP.")
# @ace_param_options(op "="==  equal to, "!="=≠  not equal to, <=<  less than, "<="=≤  at most, >=>  greater than, ">="=≥  at least)
# @ace_codegen_template("Storylets.add_requirement_key({id}, {quality_key}, "{op}", {other_key})")
func add_requirement_key(id: String, quality_key: String, op: String, other_key: String) -> void:
	var req: StoryRequirement = StoryRequirement.new()
	req.key = quality_key
	req.op = op
	req.value = other_key
	req.value_key = true
	_story(id).reqs.append(req)

# @ace_action
# @ace_name("Add Chance Requirement")
# @ace_description("A probability gate: the storylet is eligible only percent% of the time, re-rolled on every Evaluate/Draw. Use it to make a beat show only sometimes.")
# @ace_codegen_template("Storylets.add_chance_requirement({id}, {percent})")
func add_chance_requirement(id: String, percent: float) -> void:
	var req: StoryRequirement = StoryRequirement.new()
	req.op = "chance"
	req.value = clampf(percent, 0.0, 100.0)
	_story(id).reqs.append(req)

# @ace_action
# @ace_name("Add Recency Requirement")
# @ace_description("An anti-repeat (or must-be-recent) gate by DRAW history: eligible only when this storylet was / was not among the last N drawn storylets. The words for mode are the constants MODE_NOT_RECENT, MODE_RECENT.")
# @ace_param_options(mode not_recent=was NOT drawn recently, recent=was drawn recently)
# @ace_codegen_template("Storylets.add_recency_requirement({id}, "{mode}", {within})")
func add_recency_requirement(id: String, mode: String, within: int) -> void:
	var req: StoryRequirement = StoryRequirement.new()
	req.op = mode
	req.value = within
	_story(id).reqs.append(req)

# @ace_action
# @ace_name("Set Quality")
# @ace_description("Stores a quality value (a number like courage=3, or text like location="tavern"). Requirements read these.")
# @ace_codegen_template("Storylets.set_quality({key}, {value})")
func set_quality(key: String, value: Variant) -> void:
	_qualities[key] = value

# @ace_action
# @ace_name("Increment Quality")
# @ace_description("Adds to a numeric quality (creating it at 0 if new).")
# @ace_codegen_template("Storylets.increment_quality({key}, {amount})")
func increment_quality(key: String, amount: float) -> void:
	_qualities[key] = _num(_qualities.get(key, 0.0)) + amount

# @ace_action
# @ace_name("Clear Quality")
# @ace_description("Removes a quality key.")
# @ace_codegen_template("Storylets.clear_quality({key})")
func clear_quality(key: String) -> void:
	_qualities.erase(key)

# @ace_action
# @ace_name("Evaluate")
# @ace_description("Rebuilds the available list: every eligible storylet, ordered by weight (highest first). Use the Available expressions to show a menu.")
# @ace_codegen_template("Storylets.evaluate()")
func evaluate() -> void:
	_available.clear()
	for id: String in _lib:
		if _eligible(id):
			_available.append(id)
	_available.sort_custom(func(a: String, b: String) -> bool: return _lib[a].weight > _lib[b].weight)

# @ace_action
# @ace_featured
# @ace_name("Draw")
# @ace_description("Evaluates, then activates the highest-weight eligible storylet and fires On Storylet Drawn (or On None Available if nothing qualifies).")
# @ace_codegen_template("Storylets.draw()")
func draw() -> void:
	evaluate()
	if _available.is_empty():
		on_none_available.emit()
		return
	_activate(str(_available[0]))

# @ace_action
# @ace_name("Draw Weighted")
# @ace_description("Like Draw, but picks randomly among the eligible storylets in proportion to their weight (for variety).")
# @ace_codegen_template("Storylets.draw_weighted()")
func draw_weighted() -> void:
	evaluate()
	if _available.is_empty():
		on_none_available.emit()
		return
	var total: float = 0.0
	for id: String in _available:
		total += maxf(_lib[id].weight, 0.0)
	if total <= 0.0:
		_activate(str(_available[0]))
		return
	var r: float = _rand_float() * total
	for id: String in _available:
		r -= maxf(_lib[id].weight, 0.0)
		if r <= 0.0:
			_activate(id)
			return
	_activate(str(_available[_available.size() - 1]))

# @ace_action
# @ace_name("Choose")
# @ace_description("Resolves the active storylet's choice by id: applies that choice's effects, fires On Choice Made, then clears the active storylet. Only an ELIGIBLE choice resolves. React inside On Choice Made.")
# @ace_codegen_template("Storylets.choose({choice_id})")
func choose(choice_id: String) -> void:
	if _active.is_empty():
		return
	var picked: StoryChoice = _choice(_active, choice_id)
	if picked == null or not _choice_ok(picked, _active):
		return
	for eff: StoryEffect in picked.effects:
		_apply_effect(eff)
	_chosen = choice_id
	on_choice_made.emit()
	_active = ""

# @ace_action
# @ace_name("Use Advanced Random")
# @ace_description("When on, Draw Weighted picks using the shared AdvancedRandom autoload instead of Godot's own randf(), so one seed drives your whole game's randomness. When off (the default) it uses randf(). Needs the Advanced Random pack installed (it safely falls back if not).")
# @ace_codegen_template("Storylets.use_advanced_random({enabled})")
func use_advanced_random(enabled: bool) -> void:
	_use_shared = enabled

# @ace_action
# @ace_name("Load From Resource")
# @ace_description("Registers a whole storybook from a StoryletResource asset (a .tres you fill in the Inspector) in one step, instead of a wall of Define Storylet actions. Additive: it defines each storylet and adds its requirements, choices, effects and meta, so you can still tweak the library with the discrete actions afterwards.")
# @ace_codegen_template("Storylets.load_from_resource({resource})")
func load_from_resource(resource: Resource) -> void:
	if resource == null:
		return
	_say_problems(resource)
	_load_grids(resource)

# @ace_action
# @ace_name("Load From JSON")
# @ace_description("Registers a whole storybook from a JSON string in one step - the same grid shape as a StoryletResource (an object with storylets / requirements / choices / choice_requirements / effects / choice_effects / meta arrays), so you can hot-reload narrative content or load user-made / downloaded books at runtime. Additive and forgiving like Load From Resource; ops may be symbols (>=) or word tokens (gte). Invalid or non-object JSON is ignored - check it first with Validate Book JSON.")
# @ace_codegen_template("Storylets.load_from_json({json})")
func load_from_json(json: String) -> void:
	_load_grids(_parse_book(json))

# @ace_action
# @ace_name("Dismiss")
# @ace_description("Clears the active storylet without making a choice (the play still counted).")
# @ace_codegen_template("Storylets.dismiss()")
func dismiss() -> void:
	_active = ""

# @ace_action
# @ace_name("Reset Play Count")
# @ace_description("Lets a one-shot or limited storylet play again.")
# @ace_codegen_template("Storylets.reset_play_count({id})")
func reset_play_count(id: String) -> void:
	_plays.erase(id)
	_last_played.erase(id)

# @ace_action
# @ace_name("Reset All History")
# @ace_description("Clears every play count, cooldown, and the recency draw-history (e.g. on New Game).")
# @ace_codegen_template("Storylets.reset_all_history()")
func reset_all_history() -> void:
	_plays.clear()
	_last_played.clear()
	_selection_order.clear()

# @ace_condition
# @ace_name("Has Active Storylet")
# @ace_description("Whether a storylet is currently active (drawn, not yet resolved).")
# @ace_codegen_template("Storylets.has_active()")
func has_active() -> bool:
	return not _active.is_empty()

# @ace_condition
# @ace_name("Is Available")
# @ace_description("Whether a storylet is in the current available list (call Evaluate first).")
# @ace_codegen_template("Storylets.is_available({id})")
func is_available(id: String) -> bool:
	return id in _available

# @ace_condition
# @ace_name("Has Quality")
# @ace_description("Whether a quality key has been set.")
# @ace_codegen_template("Storylets.has_quality({key})")
func has_quality(key: String) -> bool:
	return _qualities.has(key)

# @ace_condition
# @ace_name("Has Been Played")
# @ace_description("Whether a storylet has played at least once.")
# @ace_codegen_template("Storylets.has_been_played({id})")
func has_been_played(id: String) -> bool:
	return _plays.get(id, 0) > 0

# @ace_condition
# @ace_name("Is On Cooldown")
# @ace_description("Whether a storylet is still cooling down.")
# @ace_codegen_template("Storylets.is_on_cooldown({id})")
func is_on_cooldown(id: String) -> bool:
	var s: StoryletRecord = _lib.get(id, null) as StoryletRecord
	return s != null and s.cooldown > 0.0 and _last_played.has(id) and _clock - _last_played[id] < s.cooldown

# @ace_condition
# @ace_name("Is Library Empty")
# @ace_description("Whether no storylets are registered.")
# @ace_codegen_template("Storylets.is_library_empty()")
func is_library_empty() -> bool:
	return _lib.is_empty()

# @ace_condition
# @ace_name("Book Resource Is Valid")
# @ace_description("Whether a StoryletResource is free of structural problems - every requirement / choice / effect / meta row names a defined storylet, every choice-rule row names a real choice, and no storylet id is blank or duplicated. Read the specific problems with Validate Book Resource.")
# @ace_codegen_template("Storylets.book_resource_is_valid({resource})")
func book_resource_is_valid(resource: Resource) -> bool:
	return _validate_book(resource).is_empty()

# @ace_condition
# @ace_name("JSON Book Is Valid")
# @ace_description("Whether a JSON storybook parses and is free of structural problems - the JSON equivalent of Book Resource Is Valid. Read the specific problems (including a parse failure) with Validate Book JSON.")
# @ace_codegen_template("Storylets.json_book_is_valid({json})")
func json_book_is_valid(json: String) -> bool:
	return _validate_json(json).is_empty()

# @ace_expression
# @ace_name("Quality Number")
# @ace_description("A quality as a number (0 if unset).")
# @ace_codegen_template("Storylets.quality_number({key})")
func quality_number(key: String) -> float:
	return _num(_qualities.get(key, 0.0))

# @ace_expression
# @ace_name("Quality Text")
# @ace_description("A quality as text ("" if unset).")
# @ace_codegen_template("Storylets.quality_text({key})")
func quality_text(key: String) -> String:
	return _text(_qualities.get(key, ""))

# @ace_expression
# @ace_name("Available Count")
# @ace_description("How many storylets are eligible (after Evaluate/Draw).")
# @ace_codegen_template("Storylets.available_count()")
func available_count() -> int:
	return _available.size()

# @ace_expression
# @ace_name("Available Id")
# @ace_description("The eligible storylet id at a position ("" out of range).")
# @ace_codegen_template("Storylets.available_id({index})")
func available_id(index: int) -> String:
	return str(_available[index]) if index >= 0 and index < _available.size() else ""

# @ace_expression
# @ace_name("Available Title")
# @ace_description("The title of the eligible storylet at a position.")
# @ace_codegen_template("Storylets.available_title({index})")
func available_title(index: int) -> String:
	return str(_lib[_available[index]].title) if index >= 0 and index < _available.size() else ""

# @ace_expression
# @ace_name("Active Id")
# @ace_description("The active storylet id ("" if none).")
# @ace_codegen_template("Storylets.active_id()")
func active_id() -> String:
	return _active

# @ace_expression
# @ace_name("Active Title")
# @ace_description("The active storylet's title.")
# @ace_codegen_template("Storylets.active_title()")
func active_title() -> String:
	return str(_lib[_active].title) if _lib.has(_active) else ""

# @ace_expression
# @ace_name("Active Body")
# @ace_description("The active storylet's body text.")
# @ace_codegen_template("Storylets.active_body()")
func active_body() -> String:
	return str(_lib[_active].body) if _lib.has(_active) else ""

# @ace_expression
# @ace_name("Choice Count")
# @ace_description("How many ELIGIBLE choices the active storylet offers (choices whose requirements fail are not counted).")
# @ace_codegen_template("Storylets.active_choice_count()")
func active_choice_count() -> int:
	return _active_choices().size()

# @ace_expression
# @ace_name("Choice Id At")
# @ace_description("The id of the eligible choice at a position on the active storylet.")
# @ace_codegen_template("Storylets.choice_id_at({index})")
func choice_id_at(index: int) -> String:
	var c: Array[StoryChoice] = _active_choices()
	return c[index].id if index >= 0 and index < c.size() else ""

# @ace_expression
# @ace_name("Choice Text At")
# @ace_description("The label of the eligible choice at a position on the active storylet.")
# @ace_codegen_template("Storylets.choice_text_at({index})")
func choice_text_at(index: int) -> String:
	var c: Array[StoryChoice] = _active_choices()
	return c[index].text if index >= 0 and index < c.size() else ""

# @ace_expression
# @ace_name("Chosen Id")
# @ace_description("The choice just picked (inside On Choice Made).")
# @ace_codegen_template("Storylets.chosen_id()")
func chosen_id() -> String:
	return _chosen

# @ace_expression
# @ace_name("Forecast Storylet Effects")
# @ace_description("A readable preview of the quality changes a storylet applies when drawn, e.g. "gold -10, gate_open = 1". Never changes anything - put it on a button.")
# @ace_codegen_template("Storylets.forecast_storylet_effects({id})")
func forecast_storylet_effects(id: String) -> String:
	return _forecast((_lib[id] as StoryletRecord).effects) if _lib.has(id) else ""

# @ace_expression
# @ace_name("Forecast Choice Effects")
# @ace_description("A readable preview of the quality changes a choice applies when picked. Pass Active Id() for the current storylet. Never changes anything.")
# @ace_codegen_template("Storylets.forecast_choice_effects({id}, {choice_id})")
func forecast_choice_effects(id: String, choice_id: String) -> String:
	var c: StoryChoice = _choice(id, choice_id)
	return _forecast(c.effects) if c != null else ""

# @ace_expression
# @ace_name("Active Meta")
# @ace_description("A meta value on the active storylet ("" if unset).")
# @ace_codegen_template("Storylets.active_meta({key})")
func active_meta(key: String) -> String:
	return str(_lib[_active].meta.get(key, "")) if _lib.has(_active) else ""

# @ace_expression
# @ace_name("Storylet Meta")
# @ace_description("A meta value on any registered storylet by id, without drawing it ("" if unset).")
# @ace_codegen_template("Storylets.storylet_meta({id}, {key})")
func storylet_meta(id: String, key: String) -> String:
	return str(_lib[id].meta.get(key, "")) if _lib.has(id) else ""

# @ace_expression
# @ace_name("Available Meta")
# @ace_description("A meta value on the eligible storylet at a position in the available list.")
# @ace_codegen_template("Storylets.available_meta({index}, {key})")
func available_meta(index: int, key: String) -> String:
	if index < 0 or index >= _available.size():
		return ""
	return str(_lib[_available[index]].meta.get(key, ""))

# @ace_expression
# @ace_name("Play Count")
# @ace_description("How many times a storylet has played.")
# @ace_codegen_template("Storylets.play_count({id})")
func play_count(id: String) -> int:
	return _plays.get(id, 0)

# @ace_expression
# @ace_name("Cooldown Remaining")
# @ace_description("Seconds left on a storylet's cooldown (0 if ready).")
# @ace_codegen_template("Storylets.cooldown_remaining({id})")
func cooldown_remaining(id: String) -> float:
	var s: StoryletRecord = _lib.get(id, null) as StoryletRecord
	if s == null or s.cooldown <= 0.0 or not _last_played.has(id):
		return 0.0
	return maxf(s.cooldown - (_clock - _last_played[id]), 0.0)

# @ace_expression
# @ace_name("Storylet Count")
# @ace_description("How many storylets are registered.")
# @ace_codegen_template("Storylets.storylet_count()")
func storylet_count() -> int:
	return _lib.size()

# @ace_expression
# @ace_name("Validate Book Resource")
# @ace_description("Checks a StoryletResource's grids and returns each structural problem - a requirement / choice / effect / meta row naming a storylet (or choice) that does not exist, a blank storylet id, or a duplicate id that silently overrides an earlier storylet - one per line, "" when the book is clean. Print it while authoring to catch typos in the tables.")
# @ace_codegen_template("Storylets.validate_resource({resource})")
func validate_resource(resource: Resource) -> String:
	return "\n".join(_validate_book(resource))

# @ace_expression
# @ace_name("Validate Book JSON")
# @ace_description("Checks a JSON storybook and returns each structural problem one per line, "" when clean - the JSON twin of Validate Book Resource. Also reports "not valid JSON" for a parse failure and a non-object root, so it doubles as a JSON syntax check before Load From JSON.")
# @ace_codegen_template("Storylets.validate_json({json})")
func validate_json(json: String) -> String:
	return "\n".join(_validate_json(json))

func _rand_float() -> float:
	# Randomness source: the shared AdvancedRandom autoload when Use Advanced Random is on and the
	# pack is installed, otherwise Godot's own randf() (the default - unchanged behaviour).
	if _use_shared and is_inside_tree():
		var shared: Node = get_node_or_null("/root/AdvancedRandom")
		if shared != null:
			return shared.random_value()
	return randf()

func _num(v: Variant) -> float:
	if v is float or v is int:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return (v as String).to_float()
	return 0.0

func _text(v: Variant) -> String:
	return "" if v == null else str(v)

func _req_ok(req: StoryRequirement, id: String) -> bool:
	# One requirement against the current qualities. Missing quality = 0 / "". `id` is the storylet
	# being evaluated (recency reads it). chance re-rolls each call; recency reads the draw history;
	# a key-vs-key rule (value_key) compares the quality against ANOTHER quality's current value.
	match req.op:
		"chance":
			return _rand_float() * 100.0 < _num(req.value)
		"recent", "not_recent":
			var within: int = int(_num(req.value))
			var recent: bool = _selection_order.slice(maxi(_selection_order.size() - within, 0)).has(id)
			return recent if req.op == "recent" else not recent
	var have: Variant = _qualities.get(req.key, null)
	var want: Variant = _qualities.get(req.value, null) if req.value_key else req.value
	var textual: bool = want is String and not (want as String).is_valid_float()
	match req.op:
		"=":
			return _text(have) == _text(want) if textual else is_equal_approx(_num(have), _num(want))
		"!=":
			return _text(have) != _text(want) if textual else not is_equal_approx(_num(have), _num(want))
		">":
			return _num(have) > _num(want)
		">=":
			return _num(have) >= _num(want)
		"<":
			return _num(have) < _num(want)
		"<=":
			return _num(have) <= _num(want)
	return true

func _eligible(id: String) -> bool:
	# Whether a storylet passes ALL requirements, its play limit, and its cooldown right now.
	var s: StoryletRecord = _lib[id]
	if s.max_plays >= 0.0 and _plays.get(id, 0) >= int(s.max_plays):
		return false
	if s.cooldown > 0.0 and _last_played.has(id) and _clock - _last_played[id] < s.cooldown:
		return false
	for req: StoryRequirement in s.reqs:
		if not _req_ok(req, id):
			return false
	return true

func _apply_effect(eff: StoryEffect) -> void:
	# Applies one effect to the qualities store (the storylet/choice's declared consequence).
	var key: String = eff.key
	if key.is_empty():
		return
	match eff.op:
		"set":
			_qualities[key] = eff.value
		"inc":
			_qualities[key] = _num(_qualities.get(key, 0.0)) + _num(eff.value)
		"dec":
			_qualities[key] = _num(_qualities.get(key, 0.0)) - _num(eff.value)
		"toggle":
			_qualities[key] = 0.0 if _num(_qualities.get(key, 0.0)) != 0.0 else 1.0
		"delete":
			_qualities.erase(key)

func _forecast(effects: Array[StoryEffect]) -> String:
	# A readable one-line preview of a list of effects, e.g. "gold -10, gate_open = 1". Never mutates.
	var parts: PackedStringArray = PackedStringArray()
	for eff: StoryEffect in effects:
		var key: String = eff.key
		match eff.op:
			"set":
				parts.append("%s = %s" % [key, str(eff.value)])
			"inc":
				parts.append("%s +%s" % [key, str(eff.value)])
			"dec":
				parts.append("%s -%s" % [key, str(eff.value)])
			"toggle":
				parts.append("toggle %s" % key)
			"delete":
				parts.append("clear %s" % key)
	return ", ".join(parts)

func _choice_ok(choice: StoryChoice, id: String) -> bool:
	# Whether a choice's own requirements pass right now (only eligible choices are shown/pickable).
	for req: StoryRequirement in choice.reqs:
		if not _req_ok(req, id):
			return false
	return true

func _rows(source: Variant, field: String) -> Array:
	# A grid field off a book source - a StoryletResource (a property) OR a parsed JSON object (a key);
	# both respond to .get(field). Returns an Array of row dicts; a stray non-Dictionary element (a
	# hand-corrupted .tres or JSON) is dropped rather than crashing the typed `for row: Dictionary` loops.
	var out: Array = _book_rows(source, field)
	var v: Variant = source.get(field)
	if not v is Array:
		return out
	for e: Variant in v:
		if e is Dictionary:
			out.append(e)
	return out

func _book_rows(source: Variant, field: String) -> Array:
	# The rows one older grid would hold for a typed book (a StoryletResource's `book`, each storylet holding
	# its own rules, changes and choices), in the order the older grid kept them, so a typed book and the same
	# book saved the older way load identically, draw for draw. Empty for a JSON book or an old resource.
	var out: Array = []
	if not source is Resource:
		return out
	var book: Variant = source.get("book")
	if not book is Array:
		return out
	for entry: Variant in book:
		if not entry is Resource:
			continue
		var sid: String = _text(entry.get("id"))
		match field:
			"storylets":
				out.append({"id": sid, "title": _text(entry.get("title")), "body": _text(entry.get("body")), "weight": entry.get("weight"), "cooldown": entry.get("cooldown"), "max_plays": entry.get("max_plays")})
			"requirements":
				out.append_array(_rule_rows(entry.get("rules"), sid, ""))
			"effects":
				out.append_array(_change_rows(entry.get("changes"), sid, ""))
			"meta":
				var meta: Variant = entry.get("meta")
				if meta is Dictionary:
					for key: Variant in meta:
						out.append({"storylet": sid, "key": str(key), "value": meta[key]})
			_:
				var choices: Variant = entry.get("choices")
				for choice: Variant in choices if choices is Array else []:
					if not choice is Resource:
						continue
					var cid: String = _text(choice.get("id"))
					if field == "choices":
						out.append({"storylet": sid, "choice_id": cid, "text": _text(choice.get("text"))})
					elif field == "choice_requirements":
						out.append_array(_rule_rows(choice.get("rules"), sid, cid))
					elif field == "choice_effects":
						out.append_array(_change_rows(choice.get("changes"), sid, cid))
	return out

func _rule_rows(rules: Variant, sid: String, cid: String) -> Array:
	# The older grid rows of a list of StoryletRule, for a storylet (or for one of its choices when `cid` is set).
	var out: Array = []
	for rule: Variant in rules if rules is Array else []:
		if not rule is Resource:
			continue
		var row: Dictionary = {"storylet": sid, "op": _RULE_WORDS[clampi(int(rule.get("kind")), 0, _RULE_WORDS.size() - 1)], "key": _text(rule.get("key")), "value": _text(rule.get("value")), "value_is_key": bool(rule.get("value_is_key"))}
		if not cid.is_empty():
			row["choice_id"] = cid
		out.append(row)
	return out

func _change_rows(changes: Variant, sid: String, cid: String) -> Array:
	# The same for a list of StoryletChange.
	var out: Array = []
	for change: Variant in changes if changes is Array else []:
		if not change is Resource:
			continue
		var row: Dictionary = {"storylet": sid, "op": _CHANGE_WORDS[clampi(int(change.get("kind")), 0, _CHANGE_WORDS.size() - 1)], "key": _text(change.get("key")), "value": _text(change.get("value"))}
		if not cid.is_empty():
			row["choice_id"] = cid
		out.append(row)
	return out

func _cell(row: Dictionary, key: String, default: Variant) -> Variant:
	# One cell off a row, treating a PRESENT-but-null value as missing so the default still applies.
	# JSON writes an omitted field as null ("max_plays": null), and Dictionary.get only falls back to
	# its default when the key is ABSENT - without this, such a cell would read as 0 and, for max_plays,
	# silently make the storylet permanently ineligible.
	var v: Variant = row.get(key, default)
	return default if v == null else v

func _norm_value(v: Variant) -> Variant:
	# JSON numbers always parse as float, so an integral 10.0 would read as "10.0" where the equivalent
	# resource String cell reads "10". Normalising an integral float to an int keeps a JSON book and a
	# .tres book displaying identically (forecasts, meta reads) without changing any arithmetic.
	if v is float and is_finite(v) and absf(v) < 9007199254740992.0 and v == floor(v):
		return int(v)
	return v

func _op_symbol(op: String) -> String:
	# A StoryletResource op column stores a WORD token (a table dropdown cannot hold ">=", whose "="
	# is a reserved marker char), so map it to the symbol the eligibility check uses. A symbol that
	# arrives verbatim passes straight through.
	match op:
		"gte": return ">="
		"gt": return ">"
		"lte": return "<="
		"lt": return "<"
		"eq": return "="
		"neq": return "!="
	return op

func _validate_book(source: Variant) -> PackedStringArray:
	# Reads a book source (a StoryletResource OR a parsed JSON object) and lists the references a load
	# would silently skip - a row naming a storylet id (or a choice on it) that is not defined - plus
	# blank and duplicate storylet ids. Empty when the book is clean. Shared by both validate ACEs.
	var problems: PackedStringArray = []
	if source == null:
		problems.append("no book (null)")
		return problems
	# A grid that is present but is not a list of rows loads as NOTHING. Report the shape, otherwise
	# a book whose content silently vanishes (a JSON object where an array belongs) reads as clean.
	for field: String in ["storylets", "requirements", "choices", "choice_requirements", "effects", "choice_effects", "meta"]:
		var raw: Variant = source.get(field)
		if raw == null:
			continue
		if not raw is Array:
			problems.append("%s: expected a list of rows, got %s (the whole grid is skipped)" % [field, type_string(typeof(raw))])
			continue
		var at: int = 0
		for entry: Variant in raw:
			if not entry is Dictionary:
				problems.append("%s[%d]: not a row, got %s (skipped)" % [field, at, type_string(typeof(entry))])
			at += 1
	# Ids a load would actually RESOLVE: the ones this book defines plus the ones already registered
	# (the loader is additive), so a row pointing at a storylet from an earlier load or a Define
	# Storylet action is not mis-reported as dangling. `book_ids` stays book-local for duplicate ids.
	var known: Dictionary = {}
	var choices: Dictionary = {}
	for live_id: String in _lib:
		known[live_id] = true
		var live_choices: Dictionary = {}
		for c: StoryChoice in (_lib[live_id] as StoryletRecord).choices:
			live_choices[c.id] = true
		choices[live_id] = live_choices
	var book_ids: Dictionary = {}
	var i: int = 0
	for row: Dictionary in _rows(source, "storylets"):
		var sid: String = str(_cell(row, "id", ""))
		if sid.is_empty():
			problems.append("storylets[%d]: blank id (row skipped)" % i)
		else:
			if book_ids.has(sid):
				problems.append("storylets[%d]: duplicate id '%s' (overrides the earlier one)" % [i, sid])
			book_ids[sid] = true
			known[sid] = true
		i += 1
	i = 0
	for row: Dictionary in _rows(source, "choices"):
		var sid2: String = str(_cell(row, "storylet", ""))
		if not known.has(sid2):
			problems.append("choices[%d]: unknown storylet '%s'" % [i, sid2])
		else:
			if not choices.has(sid2):
				choices[sid2] = {}
			choices[sid2][str(_cell(row, "choice_id", ""))] = true
		i += 1
	for field: String in ["requirements", "effects", "meta"]:
		i = 0
		for row: Dictionary in _rows(source, field):
			var rid: String = str(_cell(row, "storylet", ""))
			if not known.has(rid):
				problems.append("%s[%d]: unknown storylet '%s'" % [field, i, rid])
			i += 1
	for field: String in ["choice_requirements", "choice_effects"]:
		i = 0
		for row: Dictionary in _rows(source, field):
			var rid2: String = str(_cell(row, "storylet", ""))
			var cid: String = str(_cell(row, "choice_id", ""))
			if not (choices.get(rid2, {}) as Dictionary).has(cid):
				problems.append("%s[%d]: no choice '%s' on storylet '%s'" % [field, i, cid, rid2])
			i += 1
	# A typed book finds a choice by its id, so two choices of one storylet with the same id would leave the
	# second one without its rules and changes.
	var typed_book: Variant = source.get("book") if source is Resource else null
	for entry: Variant in typed_book if typed_book is Array else []:
		if not entry is Resource:
			continue
		var seen: Dictionary = {}
		var own_choices: Variant = entry.get("choices")
		for choice: Variant in own_choices if own_choices is Array else []:
			if choice is Resource:
				var twice: String = str(choice.get("id"))
				if seen.has(twice):
					problems.append("book: the choice '%s' appears twice on storylet '%s' (only the first takes its rules and changes)" % [twice, str(entry.get("id"))])
				seen[twice] = true
	return problems

func _say_problems(source: Variant) -> void:
	# Says each problem a book has, once per load, with the row and the name, so a slip typed into a .tres is not
	# silent. A row naming a storylet an earlier load defined is not a problem (see _validate_book).
	var where: String = "the book"
	if source is Resource and not (source as Resource).resource_path.is_empty():
		where = (source as Resource).resource_path
	for problem: String in _validate_book(source):
		push_warning("Storylets: Load From Resource found a problem in %s - %s" % [where, problem])

func _load_grids(source: Variant) -> void:
	# The shared loader core: reads the grids off a book source (a StoryletResource or a parsed JSON
	# object) and replays them into the live library. Additive and forgiving - a row naming an undefined
	# storylet (or a choice on it) is skipped, never conjuring a phantom (see _choice, which is read-only).
	for row: Dictionary in _rows(source, "storylets"):
		var sid: String = str(_cell(row, "id", ""))
		if sid.is_empty():
			continue
		define_storylet(sid, str(_cell(row, "title", "")), str(_cell(row, "body", "")))
		_lib[sid].weight = maxf(_num(_cell(row, "weight", 1.0)), 0.0)
		_lib[sid].cooldown = maxf(_num(_cell(row, "cooldown", 0.0)), 0.0)
		_lib[sid].max_plays = _num(_cell(row, "max_plays", -1.0))
	for row: Dictionary in _rows(source, "requirements"):
		if _lib.has(str(_cell(row, "storylet", ""))):
			_lib[str(_cell(row, "storylet", ""))].reqs.append(_req_from_row(row))
	for row: Dictionary in _rows(source, "choices"):
		if _lib.has(str(_cell(row, "storylet", ""))):
			add_choice(str(_cell(row, "storylet", "")), str(_cell(row, "choice_id", "")), str(_cell(row, "text", "")))
	for row: Dictionary in _rows(source, "choice_requirements"):
		var cr: StoryChoice = _choice(str(_cell(row, "storylet", "")), str(_cell(row, "choice_id", "")))
		if cr != null:
			cr.reqs.append(_req_from_row(row))
	for row: Dictionary in _rows(source, "effects"):
		if _lib.has(str(_cell(row, "storylet", ""))):
			_lib[str(_cell(row, "storylet", ""))].effects.append(_effect_from_row(row))
	for row: Dictionary in _rows(source, "choice_effects"):
		var ce: StoryChoice = _choice(str(_cell(row, "storylet", "")), str(_cell(row, "choice_id", "")))
		if ce != null:
			ce.effects.append(_effect_from_row(row))
	for row: Dictionary in _rows(source, "meta"):
		if _lib.has(str(_cell(row, "storylet", ""))):
			_lib[str(_cell(row, "storylet", ""))].meta[str(_cell(row, "key", ""))] = _norm_value(_cell(row, "value", ""))

func _parse_book(json_text: String) -> Dictionary:
	# Parses a JSON storybook (the same grid shape as a StoryletResource: an object with storylets /
	# requirements / choices / ... arrays) into a Dictionary, or {} when the text is not a JSON object.
	var reader: JSON = JSON.new()
	if reader.parse(json_text) != OK:
		return {}
	return reader.data if reader.data is Dictionary else {}

func _validate_json(json_text: String) -> PackedStringArray:
	# Validates a JSON storybook: reports a parse failure (with Godot's message) or a non-object root,
	# else the same structural problems as _validate_book. Uses the instance JSON API so a bad string
	# is a returned error, not a console spew.
	var reader: JSON = JSON.new()
	if reader.parse(json_text) != OK:
		return PackedStringArray(["not valid JSON: " + reader.get_error_message()])
	if not reader.data is Dictionary:
		return PackedStringArray(["JSON root is not an object (expected { \"storylets\": [ ... ] })"])
	return _validate_book(reader.data)

func _activate(id: String) -> void:
	# Marks a storylet as played now: records the play + cooldown start + active + draw history,
	# applies its on-draw effects, and fires the trigger.
	_plays[id] = _plays.get(id, 0) + 1
	_last_played[id] = _clock
	_selection_order.append(id)
	for eff: StoryEffect in (_lib[id] as StoryletRecord).effects:
		_apply_effect(eff)
	_active = id
	on_storylet_drawn.emit()

# @ace_hidden
func save_state() -> Dictionary:
	# Save-state seam: the Save System walks any node in its persist group (or targeted
	# by Save/Load Node State) and duck-types these two methods. Plain data only.
	return {
		"qualities": _qualities.duplicate(true),
		"plays": _plays.duplicate(true),
		"selection_order": _selection_order.duplicate()
	}

# @ace_hidden
func load_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	_qualities = (state.get("qualities", {}) as Dictionary).duplicate(true)
	_plays = (state.get("plays", {}) as Dictionary).duplicate(true)
	_selection_order = (state.get("selection_order", []) as Array).duplicate()

# Storylet Weaver: register as the Storylets autoload. Define small story fragments with Add Requirement rules, mirror your game state into qualities with Set Quality, then Draw to get the best eligible storylet and react with On Storylet Drawn. This pack is an event sheet - extend it by editing it.
