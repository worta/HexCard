@tool
extends Effect

class_name ThornsEffect

@export var amount: int = 4

func get_description() -> String:
	return "Gain %d Thorns (deal %d back to attackers)." % [amount, amount]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.thorns += amount
	ctx.target_unit.queue_redraw()
	if ctx.game_scene != null and ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene.call("_refresh_hud")
	ctx.add_log("Gained %d Thorns" % amount)
	return true
