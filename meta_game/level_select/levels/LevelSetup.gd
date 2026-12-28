extends Resource

class_name Level

@export var level_name: String = "Infernal Chamber"
@export var act_number: int = 1
@export var sin_type: int = Card.Sin.LUST
@export var demon_name: String = "Lilith"
@export var demon_offer: String = ""
@export var description: String = ""
@export var is_boss: bool = false
@export var is_bargain: bool = false
@export var board_radius: int = 3
@export var enemy_configs: Array = [] # Array of Dictionaries {name, hp, atk, range, sin, color, pos}
@export var map_layout: Dictionary = {} # Optional bespoke layout {removed_cells, objects, layout_name}
@export var reward_souls: int = 35
