# Pack builder - juice_timing (when and how often a juice card plays, as a small resource; run via build_sample_behaviors.gd).
@tool

const Lib := preload("res://tools/pack_builders/_lib.gd")


## JuiceTiming: the timing words of one card, kept together.
##
## A card's delay, repeat, gap, clock, chance and strength window used to sit among its other settings as
## loose words. They now sit in one small resource a card holds as `timing`, so the base of every card
## gains one setting instead of seven, and a card of your own that exports `delay` or `chance` does not
## meet a word the base already uses. A card with no timing plays straight away, once, every time.
static func build() -> bool:
	var sheet: EventSheetResource = EventSheetResource.new()
	sheet.host_class = "Resource"
	sheet.custom_class_name = "JuiceTiming"
	sheet.tool_mode = true
	sheet.class_description = "When and how often one juice card plays: how long it waits, how many times it is felt, the gap between those times, which clock it counts and how often the dice let it through."
	var body: RawCodeRow = RawCodeRow.new()
	body.code = "\n".join(_lines())
	sheet.events.append(body)
	return Lib.save_pack(sheet, "res://eventsheet_addons/juice/juice_timing")


static func _lines() -> PackedStringArray:
	return PackedStringArray([
		"## Which clock the card counts its seconds on.",
		"enum JuiceTimeSource {",
		"\t## The game's own time: it slows with a Slow Motion card and stops when the game is paused.",
		"\tGAME,",
		"\t## Real time: a hitstop or a pause does not slow it.",
		"\tREAL,",
		"}",
		"",
		"## The words a saved list keeps for each clock.",
		"const CLOCK_WORDS: PackedStringArray = [\"game\", \"real\"]",
		"## The keys a card's timing is written under in a list kept as plain steps.",
		"const KEYS: PackedStringArray = [\"delay\", \"repeat\", \"interval\", \"clock\", \"chance\", \"min_strength\", \"max_strength\"]",
		"",
		"## How long the card waits, once the list reaches it, before it is felt.",
		"@export_range(0.0, 10.0, 0.01, \"or_greater\", \"suffix:s\") var delay: float = 0.0:",
		"\tset(value):",
		"\t\tdelay = value",
		"\t\temit_changed()",
		"## How many times the card is felt each time the list reaches it.",
		"@export_range(1, 100, 1, \"or_greater\") var repeat: int = 1:",
		"\tset(value):",
		"\t\trepeat = value",
		"\t\temit_changed()",
		"## The gap between one time the card is felt and the next, when it is felt more than once.",
		"@export_range(0.0, 10.0, 0.01, \"or_greater\", \"suffix:s\") var interval: float = 0.0:",
		"\tset(value):",
		"\t\tinterval = value",
		"\t\temit_changed()",
		"## Which clock the delay and the gap count on.",
		"@export var clock: JuiceTimeSource = JuiceTimeSource.GAME:",
		"\tset(value):",
		"\t\tclock = value",
		"\t\temit_changed()",
		"## How often the card is felt at all: 100 is every time, 50 is every other time on average.",
		"@export_range(0.0, 100.0, 0.1, \"suffix:%\") var chance: float = 100.0:",
		"\tset(value):",
		"\t\tchance = value",
		"\t\temit_changed()",
		"## The card is felt only when the play's strength is at least this. 0 means no lower limit.",
		"@export var min_strength: float = 0.0:",
		"\tset(value):",
		"\t\tmin_strength = value",
		"\t\temit_changed()",
		"## The card is felt only when the play's strength is at most this. 0 means no upper limit.",
		"@export var max_strength: float = 0.0:",
		"\tset(value):",
		"\t\tmax_strength = value",
		"\t\temit_changed()",
		"",
		"## Writes the timing into a step, only the words that differ from what a step with none of them does.",
		"func write_into(step: Dictionary) -> void:",
		"\tif delay > 0.0:",
		"\t\tstep[\"delay\"] = delay",
		"\tif repeat > 1:",
		"\t\tstep[\"repeat\"] = repeat",
		"\tif interval > 0.0:",
		"\t\tstep[\"interval\"] = interval",
		"\tif clock == JuiceTimeSource.REAL:",
		"\t\tstep[\"clock\"] = CLOCK_WORDS[clock]",
		"\tif chance < 100.0:",
		"\t\tstep[\"chance\"] = chance",
		"\tif min_strength > 0.0:",
		"\t\tstep[\"min_strength\"] = min_strength",
		"\tif max_strength > 0.0:",
		"\t\tstep[\"max_strength\"] = max_strength",
		"",
		"## The timing a step holds, or null when it holds none that differs from the plain one.",
		"static func from_step(step: Dictionary) -> JuiceTiming:",
		"\tvar made: JuiceTiming = JuiceTiming.new()",
		"\tmade.delay = float(step.get(\"delay\", 0.0))",
		"\tmade.repeat = int(step.get(\"repeat\", 1))",
		"\tmade.interval = float(step.get(\"interval\", 0.0))",
		"\tmade.clock = JuiceTimeSource.REAL if str(step.get(\"clock\", \"\")) == \"real\" else JuiceTimeSource.GAME",
		"\tmade.chance = float(step.get(\"chance\", 100.0))",
		"\tmade.min_strength = float(step.get(\"min_strength\", 0.0))",
		"\tmade.max_strength = float(step.get(\"max_strength\", 0.0))",
		"\tvar plain: Dictionary = {}",
		"\tmade.write_into(plain)",
		"\treturn made if not plain.is_empty() else null"
	])
