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
	var deck_bonus := ctx.get_actor_deck_sin_count(deck_sin_type) * bonus_per_deck_sin if (deck_sin_type >= 0 and bonus_per_deck_sin != 0) else 0
	var total := amount + deck_bonus
	ctx.target_unit.heal(total)
	ctx.add_log("%s healed %d HP" % [ctx.target_unit.unit_name, total])
	return true
