extends Unit

class_name Player

var character_class: String = "Fallen Sovereign"
var _configured_externally: bool = false

static func get_class_color(char_name: String) -> Color:
	match char_name:
		"Velvet Dancer":
			return Color(0.92, 0.30, 0.64)
		"Hollow Maw":
			return Color(0.56, 0.78, 0.24)
		"Cinder Zealot", "Heretic":
			return Color(0.92, 0.28, 0.24)
		"Mirror Thief", "Turncoat":
			return Color(0.24, 0.80, 0.62)
		"Gilded Broker":
			return Color(0.96, 0.78, 0.24)
		"Iron Sleeper":
			return Color(0.46, 0.54, 0.84)
		"Fallen Sovereign", "Penitent":
			return Color(0.84, 0.58, 0.96)
		"Apostate":
			return Color(0.74, 0.44, 0.96)
		_:
			return Color(0.95, 0.78, 0.35)

static func get_class_stats(char_name: String) -> Dictionary:
	match char_name:
		"Velvet Dancer":
			return {"max_hp": 42, "strength": 0, "base_weight": 2}
		"Hollow Maw":
			return {"max_hp": 56, "strength": 0, "base_weight": 5}
		"Cinder Zealot", "Heretic":
			return {"max_hp": 46, "strength": 1, "base_weight": 4}
		"Mirror Thief", "Turncoat":
			return {"max_hp": 40, "strength": 0, "base_weight": 3}
		"Gilded Broker":
			return {"max_hp": 48, "strength": 0, "base_weight": 4}
		"Iron Sleeper":
			return {"max_hp": 54, "strength": 0, "base_weight": 6}
		"Fallen Sovereign", "Penitent":
			return {"max_hp": 50, "strength": 0, "base_weight": 4}
		"Apostate":
			return {"max_hp": 48, "strength": 0, "base_weight": 3}
		_:
			return {"max_hp": 50, "strength": 0, "base_weight": 4}

func configure_for_class(display_name: String, char_name: String, use_local_run_hp: bool = false) -> void:
	_configured_externally = true
	is_player = true
	character_class = char_name
	unit_name = display_name
	sin_color = get_class_color(char_name)
	var st := get_class_stats(char_name)
	base_turn_weight = int(st["base_weight"])
	if use_local_run_hp:
		max_hp = GameStateNode.max_hp
		hp = GameStateNode.current_hp
		strength = GameStateNode.bonus_strength
	else:
		max_hp = int(st["max_hp"])
		hp = max_hp
		strength = int(st["strength"])
	_load_default_portrait()
	queue_redraw()

func _ready():
	is_player = true
	if not _configured_externally:
		character_class = GameStateNode.selected_character_name
		unit_name = GameStateNode.selected_character_name
		sin_color = get_class_color(character_class)
		max_hp = GameStateNode.max_hp
		hp = GameStateNode.current_hp
		strength = GameStateNode.bonus_strength
		base_turn_weight = GameStateNode.base_turn_weight
		_load_default_portrait()
	super._ready()
