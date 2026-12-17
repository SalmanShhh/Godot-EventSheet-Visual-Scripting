# @ace_tags(family, demo)
# @ace_family(Enemy)
class_name Enemy
extends Sprite2D
## A falling enemy that moves itself, marked as a Family so one rule can damage every Enemy at once.

## Hits this enemy survives before it dies.
@export var health: int = 3
## How fast (px/sec) this enemy falls.
@export var fall_speed: float = 90.0

func _ready() -> void:
	# family_enemy is the group a family takes from its class: Enemy in snake_case. The arena walks every Enemy by it.
	self.add_to_group("family_enemy")
	fall_speed = randf_range(60.0, 140.0)
	modulate = Color.from_hsv(randf(), 0.6, 1.0)
	scale = Vector2(0.4, 0.4)

func _process(delta: float) -> void:
	position.y += fall_speed * delta
	if position.y > 560.0:
		position.y = -20.0

# @ace_action
# @ace_name("Take Damage")
# @ace_category("Enemy")
# @ace_codegen_template("take_damage({amount})")
func take_damage(amount: int) -> void:
	health -= amount
	if health <= 0:
		queue_free()
