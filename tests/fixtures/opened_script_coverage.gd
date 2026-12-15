## A script that does NOT entirely read as events. Most of it lifts; two runs of indented statements
## written outside any function (which GDScript does not allow) stay as script blocks, which is what the
## reading-coverage chip counts and points a reader at.
class_name CoverageSample
extends Node2D

@export var speed: float = 200.0

	target = get_node("Target")
	muzzle = get_node("Muzzle")

@export var cooldown: float = 0.5

	shell_scene = preload("res://shell.tscn")
	spark_scene = preload("res://spark.tscn")


func _ready() -> void:
	speed = 200.0


func _process(delta: float) -> void:
	speed += delta
