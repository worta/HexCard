@tool
extends Effect

class_name StealSoulsEffect

@export var amount: int = 8

func get_description() -> String:
	return "Steal up to %d Souls. Recover them if this unit is slain before fleeing." % amount

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit):
		return false
	var thief := ctx.caster as Unit
	if thief.is_player:
		return false
	var is_local_victim: bool = (ctx.target_unit == null or ctx.game_scene == null or ctx.target_unit == ctx.game_scene.get("player"))
	if not is_local_victim:
		thief._spawn_floating_text("STOLE SOULS", Color(1.0, 0.84, 0.28))
		return true
	var souls_before := maxi(0, GameStateNode.souls)
	var stolen := mini(amount, souls_before)
	var quip := EnemyBarkLibrary.pick_soul_steal_quip(souls_before)
	if quip != "":
		thief.show_bark(quip)
	if stolen > 0:
		GameStateNode.souls -= stolen
		thief.stolen_souls += stolen
		thief._spawn_floating_text("-%d SOULS" % stolen, Color(1.0, 0.84, 0.28))
		if ctx.game_scene != null:
			var sfx = ctx.game_scene.get("sfx")
			if sfx != null and sfx.has_method("play"):
				sfx.play("coin")
			var hl = ctx.game_scene.get("hint_label")
			if hl != null:
				hl.text = "%s stole %d Souls! (Holding %d — slay it before it flees!)" % [thief.unit_name, stolen, thief.stolen_souls]
			if ctx.game_scene.has_method("_refresh_hud"):
				ctx.game_scene._refresh_hud()
		ctx.add_log("%s stole %d Souls (holding %d)" % [thief.unit_name, stolen, thief.stolen_souls])
		return true
	thief._spawn_floating_text("NO SOULS", Color(0.85, 0.78, 0.56))
	ctx.add_log("%s found no Souls to steal" % thief.unit_name)
	return true
