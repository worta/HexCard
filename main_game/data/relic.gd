@tool
extends Resource

class_name Relic

@export var id: StringName = &""
@export var name: String = ""
@export var description: String = ""
@export var rarity: String = "Common" # Common, Rare, Forbidden, Virtue
@export var category: String = "General"
@export var is_virtue: bool = false
@export var color: Color = Color(0.92, 0.78, 0.36)
@export var glyph: String = "◆"
