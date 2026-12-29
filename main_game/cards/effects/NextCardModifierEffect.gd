@tool
extends Effect

class_name NextCardModifierEffect

@export var double_cast: bool = false
@export var energy_discount: int = 0

func get_description() -> String:
	var parts: Array[String] = []
	if double_cast:
		parts.append("Your next card played this turn is cast TWICE!")
	if energy_discount > 0:
		parts.append("Your next card this turn costs %d less Energy (min 0)." % energy_discount)
	return " ".join(parts) if not parts.is_empty() else "Modify your next card this turn."

func apply(ctx: EffectContext) -> bool:
	if ctx.game_scene == null:
		return false
	if ctx.is_local_caster():
		if double_cast:
			ctx.game_scene.set("double_next_card", true)
		if energy_discount > 0:
			var cur := int(ctx.game_scene.get("next_card_discount"))
			ctx.game_scene.set("next_card_discount", cur + energy_discount)
		var hl = ctx.game_scene.get("hint_label")
		if hl != null:
			if double_cast:
				hl.text = "Mirror of Excess ready: your next card casts TWICE!"
			elif energy_discount > 0:
				hl.text = "Next card this turn costs %d less Energy!" % int(ctx.game_scene.get("next_card_discount"))
	ctx.add_log("Next card modifier applied (double=%s, discount=%d)" % [str(double_cast), energy_discount])
	return true
