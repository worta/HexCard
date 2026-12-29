@tool
extends Resource

class_name Effect

enum AIInfo { NEUTRAL, MOVE, ATTACK, DEFEND, BUFF, DEBUFF }
enum Duration { THIS_TURN, THIS_COMBAT, THIS_RUN }

static func get_duration_label(d: int) -> String:
	match d:
		Duration.THIS_TURN:
			return "this turn"
		Duration.THIS_RUN:
			return "this run"
		_:
			return "this combat"

@export var target_type: TargetType
@export var ai_info: int = AIInfo.NEUTRAL

func get_description() -> String:
	return ""

func get_range() -> int:
	if target_type != null:
		return target_type.cell_range
	return 0

static func get_deck_sin_bonus(deck_sin_type: int, per_card: int) -> int:
	if deck_sin_type < 0 or per_card == 0:
		return 0
	return GameStateNode.count_sin_in_deck(deck_sin_type) * per_card

static func get_deck_sin_desc(deck_sin_type: int, per_card: int, unit_label: String = "") -> String:
	if deck_sin_type < 0 or per_card <= 0:
		return ""
	var sin_name: String = Card.SIN_NAMES.get(deck_sin_type, "Sin")
	var suffix := (" " + unit_label) if unit_label != "" else ""
	return " (+%d%s per %s card in deck [%d].)" % [per_card, suffix, sin_name, GameStateNode.count_sin_in_deck(deck_sin_type)]

func requires_living_target() -> bool:
	return target_type != null and target_type.type in [
		TargetType.TargetCategory.ENEMY,
		TargetType.TargetCategory.ALLY,
		TargetType.TargetCategory.UNIT,
	]

func is_self_effect() -> bool:
	return target_type != null and target_type.type == TargetType.TargetCategory.SELF

func apply(_ctx: EffectContext) -> bool:
	return false
