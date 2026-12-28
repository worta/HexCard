@tool
extends Effect

class_name MoveSteps

@export var max_steps: int = 3

func get_range() -> int:
	return max_steps

func get_description() -> String:
	return "Move up to %d hex%s." % [max_steps, "es" if max_steps != 1 else ""]

func apply(ctx: EffectContext) -> bool:
	if ctx.board == null or ctx.caster == null:
		return false
	if ctx.board.is_cell_occupied(ctx.target_cell):
		return false
	ctx.caster.move_to_cell(ctx.target_cell)
	ctx.add_log("%s moved to (%d,%d)" % [ctx.caster.unit_name, ctx.target_cell.x, ctx.target_cell.y])
	return true
