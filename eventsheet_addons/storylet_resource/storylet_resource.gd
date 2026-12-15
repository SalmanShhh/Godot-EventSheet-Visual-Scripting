# @ace_tags(narrative, storylet, resource)
# @ace_category("Storylets")
# @ace_version(1.0.0)
@icon("res://eventsheet_addons/storylet_resource/icon.svg")
class_name StoryletResource
extends Resource
## A whole storybook as a data asset: a list of storylets, each holding its own rules, changes and choices. Load it into the Storylets autoload with Load From Resource - the data-driven alternative to a wall of Define Storylet actions.

## Choice rules saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var choice_requirements: Array = []
## Choices saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var choices: Array = []
## Choice changes saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var choice_effects: Array = []
## Storylet changes saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var effects: Array = []
## Storylet meta saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var meta: Array = []
## Storylet rules saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var requirements: Array = []
## Storylets saved the older way. Kept so an old book still loads and plays; the Doctor names any row that could not move.
@export_storage var storylets: Array = []
## A readable name for this book (for your own reference; the engine does not use it).
@export_group("Identity")
@export var book_name: String = "storylets"
# @inspector_look table:weight=weight
## The storylets in this book. Open one to see its rules, changes and choices.
@export_group("Storylets")
@export var book: Array[StoryletEntry] = []
