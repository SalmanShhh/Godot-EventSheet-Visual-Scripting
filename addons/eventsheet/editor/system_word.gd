@tool
class_name EventSheetSystemWord
extends RefCounted

# What the built-in rows are SHOWN as. "System" stays the key every icon, theme, grouping and saved
# row is looked up by; this file is the one place that turns the key into the word a reader sees,
# from the Words page's `system_card` entry (the object column of a row, a trigger, the picker's
# card, the match window and Save Studio's previews all ask here).


## What the object column and the picker's card call the built-in rows. A word typed on the Words
## page (or the ready choice "Godot") is shown as typed; otherwise it is the translated default.
static func shown() -> String:
	var chosen: String = EventSheetWords.word("system_card")
	if chosen == EventSheetWords.default_word("system_card", EventSheetWords.familiar_words_enabled()):
		return EventSheetL10n.translate(chosen)
	return chosen


## The word to DRAW for an object label: the system word for the built-in rows' label (in the editor's
## language or as the key), the label itself for every other object. Never compare what this returns.
static func shown_object(label: String) -> String:
	if label == "System" or label == EventSheetL10n.translate("System"):
		return shown()
	return label
