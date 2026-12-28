@tool
extends Effect

class_name HealEffect

@export var amount: int = 5

func get_description() -> String:
	return "Heal %d HP." % amount

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.heal(amount)
	ctx.add_log("%s healed %d HP" % [ctx.target_unit.unit_name, amount])
	return true
