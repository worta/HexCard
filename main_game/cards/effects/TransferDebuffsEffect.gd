@tool
extends Effect

class_name TransferDebuffsEffect

@export var multiplier: int = 2
@export var remove_from_self: bool = true

func get_description() -> String:
	var mode := "transfer" if remove_from_self else "copy"
	return "Transfuse (%s ×%d) debuffs." % [mode, multiplier]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target() or ctx.caster == null:
		return false
	var moved_any := false
	if ctx.caster.burn > 0:
		ctx.target_unit.add_burn(ctx.caster.burn * multiplier)
		if remove_from_self:
			ctx.caster.burn = 0
		moved_any = true
	if ctx.caster.strength < 0:
		ctx.target_unit.strength += ctx.caster.strength * multiplier
		if remove_from_self:
			ctx.caster.strength = 0
		ctx.target_unit.queue_redraw()
		moved_any = true
	if moved_any:
		ctx.caster.queue_redraw()
		ctx.add_log("%s debuffs (x%d) to %s" % ["Transferred" if remove_from_self else "Copied", multiplier, ctx.target_unit.unit_name])
	return true
