@tool
extends Effect

class_name ShieldEffect

@export var amount: int = 6
@export var bonus_per_unique_sin: int = 0
@export var bonus_per_hand_weight: int = 0
@export var double_at_hand_weight: int = 0
@export var bonus_per_step_moved: int = 0

func get_description() -> String:
	var txt := "Gain %d Shield." % amount
	if bonus_per_unique_sin > 0:
		txt += " (Sin-ful: +%d.)" % bonus_per_unique_sin
	if bonus_per_hand_weight > 0:
		txt += " (+%d per hand Weight.)" % bonus_per_hand_weight
	if double_at_hand_weight > 0:
		txt += " (Overweight: ×2 if hand Wt ≥ %d.)" % double_at_hand_weight
	if bonus_per_step_moved > 0:
		txt += " (Flow: +%d per hex moved this turn.)" % bonus_per_step_moved
	return txt

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	var total := amount
	if bonus_per_unique_sin > 0:
		total += ctx.unique_sins_played_this_turn * bonus_per_unique_sin
	var hand_wt := 0
	if (bonus_per_hand_weight > 0 or double_at_hand_weight > 0) and ctx.game_scene != null and ctx.game_scene.has_method("_get_hand_weight"):
		hand_wt = int(ctx.game_scene.call("_get_hand_weight"))
	if bonus_per_hand_weight > 0:
		total += hand_wt * bonus_per_hand_weight
	if bonus_per_step_moved > 0 and ctx.caster != null:
		total += ctx.caster.hexes_moved_this_turn * bonus_per_step_moved
	var ow_thresh := double_at_hand_weight
	if ow_thresh > 0 and GameStateNode.has_relic(&"lead_pendulum"):
		ow_thresh = maxi(1, ow_thresh - 3)
	if ow_thresh > 0 and hand_wt >= ow_thresh:
		total *= 2
	ctx.target_unit.add_shield(total)
	ctx.add_log("%s gained %d Shield" % [ctx.target_unit.unit_name, total])
	return true
