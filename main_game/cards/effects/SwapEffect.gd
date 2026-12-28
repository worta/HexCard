@tool
extends Effect

class_name SwapEffect

func get_description() -> String:
	return "Swap positions with target."

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target() or ctx.board == null or ctx.caster == null:
		return false
	ctx.board.swap_units(ctx.caster, ctx.target_unit)
	ctx.add_log("Swapped positions with %s" % ctx.target_unit.unit_name)
	return true
