@tool
extends Effect

class_name SoulScaleDamageEffect

@export var base_damage: int = 6
@export var bonus_per_souls_step: int = 0
@export var souls_step: int = 15
@export var souls_cost: int = 0
@export var bounty_souls: int = 0

func _get_area_tag() -> String:
	if target_type == null or target_type.area_type == TargetType.AreaType.SINGLE:
		return ""
	match target_type.area_type:
		TargetType.AreaType.RADIUS:
			return " (AoE Radius %d)" % maxi(0, target_type.size)
		TargetType.AreaType.LINE:
			return " (Line %d)" % maxi(1, target_type.size)
		TargetType.AreaType.RING:
			return " (Ring %d)" % maxi(1, target_type.size)
		TargetType.AreaType.CONE:
			return " (Cone)"
		_:
			return ""

func get_description() -> String:
	var txt := ""
	if souls_cost > 0:
		txt += "Spend %d Souls: " % souls_cost
	txt += "Deal %d damage%s." % [base_damage, _get_area_tag()]
	if bonus_per_souls_step > 0 and souls_step > 0:
		txt += " (+%d per %d Souls.)" % [bonus_per_souls_step, souls_step]
	if bounty_souls > 0:
		txt += " (Bounty: +%d Souls on kill.)" % bounty_souls
	return txt

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	var current_souls := ctx.get_actor_souls()
	if souls_cost > 0 and current_souls < souls_cost:
		return false
	if souls_cost > 0:
		current_souls -= souls_cost
		if ctx.is_local_caster():
			GameStateNode.souls = maxi(0, GameStateNode.souls - souls_cost)
	var total := base_damage
	if bonus_per_souls_step > 0 and souls_step > 0:
		total += int(current_souls / souls_step) * bonus_per_souls_step
	if ctx.caster != null:
		total += ctx.caster.strength
	ctx.target_unit.take_damage(total)
	if bounty_souls > 0 and (not is_instance_valid(ctx.target_unit) or ctx.target_unit.hp <= 0):
		if ctx.is_local_caster():
			GameStateNode.souls += bounty_souls
		ctx.add_log("Bounty! +%d Souls" % bounty_souls)
	ctx.add_log("Dealt %d damage" % total)
	return true
