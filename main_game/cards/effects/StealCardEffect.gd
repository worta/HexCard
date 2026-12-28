@tool
extends Effect

class_name StealCardEffect

@export var count: int = 1

func get_description() -> String:
	return "Steal %d card%s into Hand." % [count, "s" if count != 1 else ""]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target() or ctx.target_unit.is_player:
		return false
	var stolen := 0
	for _i in range(count):
		if ctx.target_unit.enemy_hand.is_empty():
			break
		var c: Card = ctx.target_unit.enemy_hand.pop_front()
		if c != null and ctx.game_scene != null and ctx.game_scene.has_method("add_stolen_card_to_hand"):
			if ctx.is_local_caster():
				ctx.game_scene.add_stolen_card_to_hand(c.duplicate(true) as Card)
			stolen += 1
	if stolen > 0:
		ctx.target_unit.queue_redraw()
		ctx.add_log("Stole %d card(s) from %s" % [stolen, ctx.target_unit.unit_name])
		return true
	return false
