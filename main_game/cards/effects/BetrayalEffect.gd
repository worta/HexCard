@tool
extends Effect

class_name BetrayalEffect

func get_description() -> String:
	return "Betrayal: Enemy strikes its nearest ally."

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	if ctx.game_scene == null or not ctx.game_scene.has_method("trigger_enemy_betrayal"):
		return false
	var ok: bool = ctx.game_scene.trigger_enemy_betrayal(ctx.target_unit)
	if ok:
		ctx.add_log("%s turned against its allies!" % ctx.target_unit.unit_name)
	return ok
