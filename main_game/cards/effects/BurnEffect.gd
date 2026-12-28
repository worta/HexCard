@tool
extends Effect

class_name BurnEffect

@export var stacks: int = 2

func get_description() -> String:
	if is_self_effect():
		return "Gain %d Burn." % stacks
	return "Apply %d Burn." % stacks

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.add_burn(stacks)
	ctx.add_log("Applied %d Burn to %s" % [stacks, ctx.target_unit.unit_name])
	return true
