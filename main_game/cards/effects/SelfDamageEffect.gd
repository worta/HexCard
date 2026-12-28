@tool
extends Effect

class_name SelfDamageEffect

@export var amount: int = 4

func get_description() -> String:
	return "Take %d damage." % amount

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not is_instance_valid(ctx.caster) or ctx.caster.hp <= 0:
		return false
	ctx.caster.take_damage(amount)
	ctx.add_log("%s took %d self-damage" % [ctx.caster.unit_name, amount])
	return true
