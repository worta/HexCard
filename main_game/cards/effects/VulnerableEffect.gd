@tool
extends Effect

class_name VulnerableEffect

@export var turns: int = 2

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
	return "Apply %d Vulnerable%s (+50%% damage taken)." % [turns, _get_area_tag()]

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	ctx.target_unit.vulnerable += turns
	ctx.target_unit.queue_redraw()
	if ctx.game_scene != null and ctx.game_scene.has_method("_refresh_hud"):
		ctx.game_scene.call("_refresh_hud")
	ctx.add_log("Applied %d Vulnerable to %s" % [turns, ctx.target_unit.unit_name])
	return true
