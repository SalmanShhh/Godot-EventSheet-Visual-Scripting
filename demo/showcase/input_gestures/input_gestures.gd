class_name InputGesturesDemo
extends Node2D
## [b]Input Gestures[/b] - the seven Input Gestures rows on the built-in controls. Press [b]Right[/b] twice quickly to dash; hold [b]Accept[/b] (Enter or Space) until the bar fills for a charged shot, or tap it for a plain one; press [b]Up[/b] and [b]Down[/b] together for a guard break; press [b]Down[/b], [b]Right[/b], [b]Accept[/b] one after another for an uppercut. The dash window and the charge time are exported numbers the rows read, so the same rows can be fed from a player option instead. Each row keeps its own small variable in this script and counts with the frame's delta, so none of it needs anything added to the scene and it all stops in a pause.

## The longest gap between the two presses of a dash, in seconds. The double press reads this variable, so a player option can feed it.
@export_range(0.1, 1, 0.05) var dash_window: float = 0.25
## How long Accept must be held for a charged shot, in seconds. The hold and the tap both read this variable.
@export_range(0.2, 2, 0.1) var charge_time: float = 0.6
## Seconds Accept has been held, counted by Count Hold Time; the bar reads it.
var charge: float = 0.0
## Dashes made.
var dashes: int = 0
## Plain shots, from a tap.
var shots: int = 0
## Charged shots, from a hold.
var charged_shots: int = 0
## Guard breaks, from two controls at once.
var guard_breaks: int = 0
## Uppercuts, from a run of controls in order.
var uppercuts: int = 0
var __held_hold1: float = 0.0
var __held_stay1: float = 0.0
var __since_dash1: float = INF
var __gap_dash1: float = INF
var __held_tap1: float = 0.0
var __before_tap1: float = 0.0
var __first_pair1: float = INF
var __second_pair1: float = INF
var __step_run1: int = 0
var __since_run1: float = 0.0

func __order_run1(controls: Array, within: float) -> bool:
	if controls.is_empty():
		return false
	if __step_run1 > 0 and __since_run1 > within:
		__step_run1 = 0
	if Input.is_action_just_pressed(controls[__step_run1]):
		__step_run1 += 1
		__since_run1 = 0.0
		if __step_run1 >= controls.size():
			__step_run1 = 0
			return true
	else:
		for control: Variant in controls:
			if Input.is_action_just_pressed(control):
				__step_run1 = 1 if control == controls[0] else 0
				__since_run1 = 0.0
	return false

func _process(delta: float) -> void:
	__gap_dash1 = __since_dash1
	__since_dash1 = 0.0 if Input.is_action_just_pressed(&"ui_right") else __since_dash1 + delta
	if Input.is_action_just_pressed(&"ui_right") and __gap_dash1 <= dash_window:
		__since_dash1 = INF
		dashes += 1
		$Player.position.x += 140.0
	__held_hold1 = __held_hold1 + delta if Input.is_action_pressed(&"ui_accept") else 0.0
	if __held_hold1 >= charge_time and __held_hold1 - delta < charge_time:
		charged_shots += 1
	__before_tap1 = __held_tap1
	__held_tap1 = __held_tap1 + delta if Input.is_action_pressed(&"ui_accept") else 0.0
	if Input.is_action_just_released(&"ui_accept") and __before_tap1 < charge_time:
		shots += 1
	charge = charge + delta if Input.is_action_pressed(&"ui_accept") else 0.0
	$HUD/ChargeBar.value = minf(charge / charge_time, 1.0) * 100.0
	$Player.modulate = Color(1.0, 0.8, 0.3) if charge >= charge_time else Color.WHITE
	$HUD/ChargeBar.modulate = Color.WHITE
	__held_stay1 = __held_stay1 + delta if Input.is_action_pressed(&"ui_accept") else 0.0
	if __held_stay1 >= charge_time:
		$HUD/ChargeBar.modulate = Color(1.0, 0.8, 0.3)
	__first_pair1 = 0.0 if Input.is_action_just_pressed(&"ui_up") else __first_pair1 + delta
	__second_pair1 = 0.0 if Input.is_action_just_pressed(&"ui_down") else __second_pair1 + delta
	if (Input.is_action_just_pressed(&"ui_up") and __second_pair1 <= 0.08) or (Input.is_action_just_pressed(&"ui_down") and __first_pair1 <= 0.08):
		__first_pair1 = INF
		__second_pair1 = INF
		guard_breaks += 1
	__since_run1 += delta
	if __order_run1(["ui_down", "ui_right", "ui_accept"], 0.3):
		uppercuts += 1
	$HUD/Info.text = tr("dashes %d    shots %d    charged shots %d    guard breaks %d    uppercuts %d") % [dashes, shots, charged_shots, guard_breaks, uppercuts]
