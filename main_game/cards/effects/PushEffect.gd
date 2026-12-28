@tool
extends Effect

class_name PushEffect

@export var distance: int = 1

func get_description() -> String:
	return "Push %d." % distance

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target() or ctx.board == null or ctx.caster == null:
		return false
	ctx.board.push_unit(ctx.target_unit, ctx.caster.board_pos, distance)
	ctx.add_log("Pushed %s by %d" % [ctx.target_unit.unit_name, distance])
	return true
