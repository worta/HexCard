@tool
extends Effect

class_name ElusiveEffect

@export var charges: int = 1

func get_description() -> String:
	return "Gain %d Elusive (when an enemy steps adjacent, slip to a free hex away)." % charges

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.elusive += charges
	if ctx.game_scene != null and ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene.call("_refresh_hud")
	ctx.add_log("Gained %d Elusive" % charges)
	return true
