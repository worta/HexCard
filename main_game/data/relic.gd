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

const CATEGORY_ICON_MAP := {
	"Pride": "res://assets/ui/icons/relic_pride.png",
	"Burn": "res://assets/ui/icons/relic_burn.png",
	"Thorns": "res://assets/ui/icons/relic_thorns.png",
	"Temp HP": "res://assets/ui/icons/relic_temphp.png",
	"Taunt": "res://assets/ui/icons/relic_taunt.png",
	"Vulnerable": "res://assets/ui/icons/relic_vulnerable.png",
	"Elusive": "res://assets/ui/icons/relic_elusive.png",
	"Flow": "res://assets/ui/icons/relic_elusive.png",
	"Weight": "res://assets/ui/icons/relic_weight.png",
	"Devour": "res://assets/ui/icons/relic_devour.png",
	"Greed": "res://assets/ui/icons/relic_greed.png",
	"Event": "res://assets/ui/icons/relic_event.png",
}

func get_icon_path() -> String:
	if is_virtue or category == "Virtue":
		return "res://assets/ui/icons/relic_virtue.png"
	if CATEGORY_ICON_MAP.has(category):
		return CATEGORY_ICON_MAP[category]
	if rarity == "Forbidden":
		return "res://assets/ui/icons/relic_event.png"
	return "res://assets/ui/icons/relic_general.png"

func get_icon() -> Texture2D:
	var p := get_icon_path()
	if ResourceLoader.exists(p):
		return ResourceLoader.load(p) as Texture2D
	return null
