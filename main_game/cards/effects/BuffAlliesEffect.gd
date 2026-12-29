@tool
extends Effect

class_name BuffAlliesEffect

@export var shield_amount: int = 0
@export var heal_amount: int = 0
@export var strength_amount: int = 0

func get_description() -> String:
	var parts: Array[String] = []
	if shield_amount > 0:
		parts.append("+%d Shield" % shield_amount)
	if heal_amount > 0:
		parts.append("Heal %d" % heal_amount)
	if strength_amount > 0:
		parts.append("+%d Strength" % strength_amount)
	return "Bolster Allies: %s to all living allies." % (", ".join(parts) if not parts.is_empty() else "Buff")

func apply(ctx: EffectContext) -> bool:
	if ctx.caster == null or not (ctx.caster is Unit) or ctx.game_scene == null:
		return false
	var caster := ctx.caster as Unit
	var allies: Array = []
	if caster.is_player:
		var cp = ctx.game_scene.get("coop_players")
		if cp is Dictionary and cp.size() > 0:
			allies = cp.values()
		else:
			allies = [caster]
	else:
		var es = ctx.game_scene.get("enemies")
		if es is Array:
			allies = es
	var affected := 0
	for a in allies:
		if not is_instance_valid(a) or not (a is Unit):
			continue
		var u := a as Unit
		if u.hp <= 0:
			continue
		if shield_amount > 0:
			u.add_shield(shield_amount, u != caster)
		if heal_amount > 0:
			u.heal(heal_amount)
		if strength_amount > 0:
			u.strength += strength_amount
			u._spawn_floating_text("+%d STR" % strength_amount, Color(1.0, 0.72, 0.28))
			u.queue_redraw()
		affected += 1
	if affected > 0:
		ctx.add_log("%s bolstered %d ally/allies" % [caster.unit_name, affected])
	return affected > 0
