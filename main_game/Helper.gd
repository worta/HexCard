extends Node2D

@export var hex_field: HexField

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F3:
		if hex_field != null:
			hex_field.show_coords = not hex_field.show_coords
			hex_field.queue_redraw()
