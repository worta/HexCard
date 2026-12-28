@tool
extends Effect

class_name UnshackledStrikeEffect

@export var shackled_damage: int = 4
@export var unleashed_damage: int = 10
@export var unleashed_move: int = 4
@export var unleashed_retreat: int = 4

func get_description() -> String:
	return "Move 1, deal %d dmg (Range 1).\nIf NO shackles remain in hand/deck: Move %d, deal %d dmg, then retreat %d hexes!" % [shackled_damage, unleashed_move, unleashed_damage, unleashed_retreat]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	var caster_unit := ctx.caster as Unit
	var unleashed := (caster_unit != null and not caster_unit.has_shackles())
	var dmg := (unleashed_damage if unleashed else shackled_damage) + (caster_unit.strength if caster_unit != null else 0)
	ctx.target_unit.take_damage(maxi(0, dmg))
	if unleashed and caster_unit != null:
		caster_unit._spawn_floating_text("UNLEASHED STRIKE!", Color(1.0, 0.38, 0.22))
	ctx.add_log("Unshackled Strike dealt %d (%s)" % [dmg, "UNLEASHED" if unleashed else "shackled"])
	return true
