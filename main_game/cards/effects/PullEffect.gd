@tool
extends Effect

class_name PullEffect

@export var distance: int = 2

func get_description() -> String:
	return "Pull %d." % distance

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target() or ctx.board == null or ctx.caster == null:
		return false
	ctx.board.pull_unit(ctx.target_unit, ctx.caster.board_pos, distance)
	ctx.add_log("Pulled %s by %d" % [ctx.target_unit.unit_name, distance])
	return true
