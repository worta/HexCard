@tool
extends Effect

class_name StrengthEffect

@export var amount: int = 1
@export_enum("This Turn", "This Combat", "This Run") var duration: int = Duration.THIS_COMBAT

func get_description() -> String:
	return "Gain +%d Strength (%s)." % [amount, Effect.get_duration_label(duration)]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.strength += amount
	ctx.target_unit.queue_redraw()
	if duration == Duration.THIS_TURN and ctx.game_scene != null and ctx.game_scene.has_method("register_end_of_turn_strength_delta"):
		ctx.game_scene.register_end_of_turn_strength_delta(ctx.target_unit, -amount)
	elif duration == Duration.THIS_RUN and ctx.target_unit.is_player and ctx.is_local_caster() and ctx.game_scene != null and ctx.game_scene.has_method("add_run_strength"):
		ctx.game_scene.add_run_strength(amount)
	ctx.add_log("%s gained +%d Strength (%s)" % [ctx.target_unit.unit_name, amount, Effect.get_duration_label(duration)])
	return true
