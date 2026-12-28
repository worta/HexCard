@tool
extends Effect

class_name DrawEffect

@export var count: int = 1

func get_description() -> String:
	return "Draw %d card%s." % [count, "s" if count != 1 else ""]

func apply(ctx: EffectContext) -> bool:
	if ctx.game_scene == null or not ctx.game_scene.has_method("draw_cards"):
		return false
	if not ctx.is_local_caster():
		return true
	ctx.game_scene.draw_cards(count)
	ctx.add_log("Drew %d card(s)" % count)
	return true
