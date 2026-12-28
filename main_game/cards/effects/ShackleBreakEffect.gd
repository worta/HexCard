@tool
extends Effect

class_name ShackleBreakEffect

func get_description() -> String:
	return "Break a shackle (Exhausts permanently). When no shackles remain in hand or deck, this unit is UNLEASHED!"

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit):
		return false
	var prisoner := ctx.caster as Unit
	if ctx.card != null:
		ctx.card.exhaust = true
	var remaining := prisoner.count_shackles() - (1 if (ctx.card != null and ctx.card in prisoner.enemy_hand) else 0)
	if remaining <= 0:
		prisoner._spawn_floating_text("UNLEASHED!", Color(1.0, 0.34, 0.22))
		if ctx.game_scene != null:
			var hl = ctx.game_scene.get("hint_label")
			if hl != null:
				hl.text = "%s broke its last shackle! IT IS UNLEASHED!" % prisoner.unit_name
	else:
		prisoner._spawn_floating_text("SHACKLE BROKEN (%d left)" % remaining, Color(0.95, 0.78, 0.34))
		if ctx.game_scene != null:
			var hl = ctx.game_scene.get("hint_label")
			if hl != null:
				hl.text = "%s shattered a shackle! (%d remaining)" % [prisoner.unit_name, remaining]
	ctx.add_log("%s broke a shackle (%d left)" % [prisoner.unit_name, maxi(0, remaining)])
	return true
