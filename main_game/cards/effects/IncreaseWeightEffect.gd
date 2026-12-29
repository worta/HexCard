@tool
extends Effect

class_name IncreaseWeightEffect

@export var amount: int = 1
@export_enum("This Turn", "This Combat", "This Run") var duration: int = Duration.THIS_COMBAT
@export var target_hand: bool = false

func get_description() -> String:
	if target_hand:
		return "Heavy Mire: All cards in hand gain +%d Wt (%s)." % [amount, Effect.get_duration_label(duration)]
	return "Weighted: +%d Wt (%s)." % [amount, Effect.get_duration_label(duration)]

func apply(ctx: EffectContext) -> bool:
	if not ctx.is_local_caster():
		return true
	if target_hand:
		if ctx.game_scene == null:
			return false
		var hand_cards = ctx.game_scene.get("current_hand")
		if hand_cards == null:
			return false
		var changed := 0
		for c in hand_cards:
			if c is Card:
				c.weight += amount
				changed += 1
				if duration == Duration.THIS_TURN and ctx.game_scene.has_method("register_end_of_turn_weight_delta"):
					ctx.game_scene.register_end_of_turn_weight_delta(c, -amount)
				elif duration == Duration.THIS_RUN and ctx.game_scene.has_method("add_run_card_weight"):
					ctx.game_scene.add_run_card_weight(c.get_effective_id(), amount)
		if changed > 0:
			var hand_node = ctx.game_scene.get("hand")
			var cur_energy = ctx.game_scene.get("energy")
			if hand_node != null and hand_node.has_method("display_hand") and cur_energy != null:
				hand_node.display_hand(hand_cards, int(cur_energy))
			if ctx.game_scene.has_method("_refresh_hud"):
				ctx.game_scene._refresh_hud()
			ctx.add_log("All %d cards in hand gain +%d Wt (%s)" % [changed, amount, Effect.get_duration_label(duration)])
		return changed > 0

	if ctx.card == null:
		return false
	ctx.card.weight += amount
	if duration == Duration.THIS_TURN and ctx.game_scene != null and ctx.game_scene.has_method("register_end_of_turn_weight_delta"):
		ctx.game_scene.register_end_of_turn_weight_delta(ctx.card, -amount)
	elif duration == Duration.THIS_RUN and ctx.game_scene != null and ctx.game_scene.has_method("add_run_card_weight"):
		ctx.game_scene.add_run_card_weight(ctx.card.get_effective_id(), amount)
	ctx.add_log("%s weight +%d (%s, now %d)" % [ctx.card.name, amount, Effect.get_duration_label(duration), ctx.card.weight])
	return true
