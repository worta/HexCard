@tool
extends Effect

class_name TempHpEffect

@export var amount: int = 8

func get_description() -> String:
	return "Gain +%d Temp HP (this combat)." % amount

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.temp_hp += amount
	ctx.target_unit.queue_redraw()
	if ctx.game_scene != null and ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene.call("_refresh_hud")
	ctx.add_log("Gained +%d Temp HP" % amount)
	return true
