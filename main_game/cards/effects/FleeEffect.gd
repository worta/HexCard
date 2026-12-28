@tool
extends Effect

class_name FleeEffect

func get_description() -> String:
	return "Flees combat! Any stolen Souls are lost."

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit):
		return false
	var runner := ctx.caster as Unit
	if runner.is_player:
		return false
	if ctx.game_scene != null and ctx.game_scene.has_method("_on_unit_fled"):
		ctx.game_scene._on_unit_fled(runner)
	elif runner.board != null:
		runner.board.unregister_unit(runner)
		runner.queue_free()
	ctx.add_log("%s fled combat!" % runner.unit_name)
	return true
