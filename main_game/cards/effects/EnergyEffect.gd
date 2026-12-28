@tool
extends Effect

class_name EnergyEffect

@export var amount: int = 1

func get_description() -> String:
	return "Gain %d Energy." % amount

func apply(ctx: EffectContext) -> bool:
	if ctx.game_scene == null or not ctx.game_scene.has_method("add_energy"):
		return false
	if not ctx.is_local_caster():
		return true
	ctx.game_scene.add_energy(amount)
	ctx.add_log("Gained %d Energy" % amount)
	return true
