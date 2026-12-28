extends Node

signal scene_change_requested(target_scene_enum: Main.SCENES, scene_data: Dictionary)
signal card_selected(card_ui: Node, card: Resource)
signal card_deselected()
signal card_played(card: Resource, target_cell: Vector2i)
signal hex_clicked(cell: Vector2i)
signal hex_hovered(cell: Vector2i)
signal unit_died(unit: Node)
signal turn_changed(is_player_turn: bool, turn_number: int)
signal level_completed(level: Resource, won: bool)
