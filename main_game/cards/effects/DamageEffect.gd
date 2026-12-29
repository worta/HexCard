@tool
extends Effect

class_name DamageEffect

@export var amount: int = 6
@export var hits: int = 1
@export var bonus_per_sin_played: int = 0
@export var bonus_per_unique_sin: int = 0
@export var bonus_per_enemy_hp_lead: int = 0
@export var hp_lead_step: int = 5
@export var bonus_per_distance: int = 0
@export var double_against_edge: bool = false
@export var bonus_per_hand_weight: int = 0
@export var double_at_hand_weight: int = 0
@export var max_hp_percent: int = 0
@export var missing_hp_percent: int = 0
@export var bonus_per_step_moved: int = 0
@export var bonus_area_size_per_strength: int = 0
@export var lifesteal_percent: int = 0
@export var deck_sin_type: int = -1
@export var bonus_per_deck_sin: int = 0

func _get_area_tag() -> String:
	if target_type == null or target_type.area_type == TargetType.AreaType.SINGLE:
		return ""
	var r := get_range()
	match target_type.area_type:
		TargetType.AreaType.RADIUS:
			return " (AoE Rng %d, Rad %d)" % [r, maxi(0, target_type.size)]
		TargetType.AreaType.LINE:
			return " (Line %d, Rng %d)" % [maxi(1, target_type.size), r]
		TargetType.AreaType.RING:
			return " (Ring %d)" % maxi(1, target_type.size)
		TargetType.AreaType.CONE:
			return " (Cone, Rng %d)" % r
		TargetType.AreaType.ALL_IN_RANGE:
			var sz := maxi(1, target_type.size)
			return " (Global — All Targets)" if sz >= 6 else (" (All Adjacent)" if sz == 1 else " (All within %d)" % sz)
		_:
			return ""

func get_description() -> String:
	var hit_txt := " ×%d" % hits if hits > 1 else ""
	var txt := "Deal %d damage%s%s." % [amount, hit_txt, _get_area_tag()]
	if bonus_per_sin_played > 0:
		txt += " (+%d per Sin played.)" % bonus_per_sin_played
	if bonus_per_unique_sin > 0:
		txt += " (Sin-ful: +%d.)" % bonus_per_unique_sin
	if bonus_per_enemy_hp_lead > 0 and hp_lead_step > 0:
		txt += " (+%d per %d enemy HP lead.)" % [bonus_per_enemy_hp_lead, hp_lead_step]
	if bonus_per_distance > 0:
		txt += " (Sniper: +%d/hex.)" % bonus_per_distance
	if double_against_edge:
		txt += " (Cornered: ×2 vs edge.)"
	if bonus_per_hand_weight > 0:
		txt += " (+%d per hand Weight.)" % bonus_per_hand_weight
	if double_at_hand_weight > 0:
		txt += " (Overweight: ×2 if hand Wt ≥ %d.)" % double_at_hand_weight
	if max_hp_percent > 0:
		txt += " (+%d%% of your Max HP.)" % max_hp_percent
	if missing_hp_percent > 0:
		txt += " (+%d%% of your missing HP.)" % missing_hp_percent
	if bonus_per_step_moved > 0:
		txt += " (Flow: +%d per hex moved this turn.)" % bonus_per_step_moved
	if bonus_area_size_per_strength > 0:
		txt += " (Swells: +1 Radius per %d Strength.)" % bonus_area_size_per_strength
	if lifesteal_percent > 0:
		txt += " (Lifesteal %d%%.)" % lifesteal_percent
	txt += Effect.get_deck_sin_desc(deck_sin_type, bonus_per_deck_sin)
	return txt

func apply(ctx: EffectContext) -> bool:
	if not ctx.has_living_target():
		return false
	var count := maxi(1, hits)
	for _i in range(count):
		if not ctx.has_living_target():
			break
		var total := amount
		if bonus_per_sin_played > 0:
			total += ctx.sins_played_this_turn * bonus_per_sin_played
		if bonus_per_unique_sin > 0:
			total += ctx.unique_sins_played_this_turn * bonus_per_unique_sin
		if bonus_per_enemy_hp_lead > 0 and hp_lead_step > 0 and ctx.caster != null:
			var lead := maxi(0, ctx.target_unit.hp - ctx.caster.hp)
			total += int(lead / hp_lead_step) * bonus_per_enemy_hp_lead
		if bonus_per_distance > 0 and ctx.caster != null and ctx.board != null:
			total += ctx.board.hex_distance(ctx.caster.board_pos, ctx.target_unit.board_pos) * bonus_per_distance
		var hand_wt := 0
		if (bonus_per_hand_weight > 0 or double_at_hand_weight > 0) and ctx.game_scene != null and ctx.game_scene.has_method("_get_hand_weight"):
			hand_wt = int(ctx.game_scene.call("_get_hand_weight"))
		if bonus_per_hand_weight > 0:
			total += hand_wt * bonus_per_hand_weight
		if max_hp_percent > 0 and ctx.caster != null:
			var eff_max := ctx.caster.max_hp + ctx.caster.temp_hp
			total += int(floor(float(eff_max) * float(max_hp_percent) / 100.0))
		if missing_hp_percent > 0 and ctx.caster != null:
			var missing_hp := maxi(0, ctx.caster.max_hp - ctx.caster.hp)
			total += int(floor(float(missing_hp) * float(missing_hp_percent) / 100.0))
		if bonus_per_step_moved > 0 and ctx.caster != null:
			total += ctx.caster.hexes_moved_this_turn * bonus_per_step_moved
		total += Effect.get_deck_sin_bonus(deck_sin_type, bonus_per_deck_sin)
		if ctx.caster != null:
			total += ctx.caster.strength
		if double_against_edge and ctx.board != null and ctx.board.is_edge_cell(ctx.target_unit.board_pos):
			total *= 2
		var ow_thresh := double_at_hand_weight
		if ow_thresh > 0 and GameStateNode.has_relic(&"lead_pendulum"):
			ow_thresh = maxi(1, ow_thresh - 3)
		if ow_thresh > 0 and hand_wt >= ow_thresh:
			total *= 2
		var hp_before := ctx.target_unit.hp
		ctx.target_unit.take_damage(total)
		var dealt_hp := maxi(0, hp_before - ctx.target_unit.hp)
		if lifesteal_percent > 0 and dealt_hp > 0 and ctx.caster != null and is_instance_valid(ctx.caster) and ctx.caster.hp > 0:
			var heal_amt := maxi(1, roundi(float(dealt_hp) * float(lifesteal_percent) / 100.0))
			ctx.caster.heal(heal_amt)
		ctx.add_log("Dealt %d damage to %s" % [total, ctx.target_unit.unit_name])
	return true
