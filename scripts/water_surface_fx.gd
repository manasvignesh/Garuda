extends Node2D


func _draw() -> void:
	var parent_world := get_parent()
	if parent_world != null and parent_world.has_method("_draw_water_fx_callback"):
		parent_world._draw_water_fx_callback(self)
