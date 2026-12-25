extends Area2D


func _ready() -> void:
	area_exited.connect(get_parent()._on_area_exited)
	body_exited.connect($".."._on_body_exited)
	body_shape_entered.connect(Callable(get_parent(), "_on_body_shape_entered"))
	area_shape_exited.connect(self._on_area_shape_exited)
	area_shape_exited.connect(Callable(self, "_on_area_shape_exited"))


func hit() -> void:
	get_tree().call_group("players", "_on_body_shape_exited", self)
	if owner.has_method("_on_area_shape_entered"):
		owner.call("_on_area_shape_entered", self)
	if has_method("_on_area_shape_exited"):
		call("_on_area_shape_exited")


func _on_area_shape_exited(_rid: RID, _area: Area2D, _shape: int, _own: int) -> void:
	pass
