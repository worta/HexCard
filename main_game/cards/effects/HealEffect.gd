@tool
extends Effect

class_name HealEffect

@export var amount: int = 5
@export var deck_sin_type: int = -1
@export var bonus_per_deck_sin: int = 0

func get_description() -> String:
	return "Heal %d HP.%s" % [amount, Effect.get_deck_sin_desc(deck_sin_type, bonus_per_deck_sin)]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	var total := amount + Effect.get_deck_sin_bonus(deck_sin_type, bonus_per_deck_sin)
	ctx.target_unit.heal(total)
	ctx.add_log("%s healed %d HP" % [ctx.target_unit.unit_name, total])
	return true
