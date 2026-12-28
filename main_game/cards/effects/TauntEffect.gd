@tool
extends Effect

class_name TauntEffect

@export var turns: int = 2

func get_description() -> String:
	return "Gain %d Taunt (enemies prioritize targeting you)." % turns

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.taunt += turns
	ctx.target_unit.queue_redraw()
	if ctx.game_scene != null and ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene.call("_refresh_hud")
	ctx.add_log("Gained %d Taunt" % turns)
	return true
