@tool
extends Effect

class_name ConditionalEffect

enum Condition {
	DOMINANT_SIN,
	LAST_CARD_COST_AT_LEAST,
	LAST_CARD_WAS_SIN,
	MIN_ENEMIES_IN_RANGE,
	BURDEN_IN_HAND,
	PLAYER_SHIELD_AT_LEAST,
	PLAYER_HP_BELOW_PERCENT,
	PLAYER_HAS_TEMP_HP,
	UNIQUE_SINS_THIS_TURN_AT_LEAST,
	MOVED_THIS_TURN_AT_LEAST,
}

@export var condition: int = Condition.DOMINANT_SIN
@export var cond_sin: int = Card.Sin.WRATH
@export var cond_value: int = 2
@export var check_range: int = 2
@export var then_effects: Array[Effect] = []
@export var else_effects: Array[Effect] = []

func _condition_met(ctx: EffectContext) -> bool:
	match condition:
		Condition.DOMINANT_SIN:
			var want: String = Card.SIN_NAMES.get(cond_sin, "")
			return want != "" and ctx.get_actor_dominant_sin() == want
		Condition.LAST_CARD_COST_AT_LEAST:
			return ctx.get_actor_last_card_cost() >= cond_value
		Condition.LAST_CARD_WAS_SIN:
			var prev_sins := ctx.get_actor_last_card_sins()
			return cond_sin in prev_sins
		Condition.MIN_ENEMIES_IN_RANGE:
			if ctx.caster == null or ctx.board == null or ctx.game_scene == null:
				return false
			var ens = ctx.game_scene.get("enemies")
			if not (ens is Array):
				return false
			var cnt := 0
			for e in ens:
				if is_instance_valid(e) and not e.is_player and e.hp > 0:
					if ctx.board.hex_distance(ctx.caster.board_pos, e.board_pos) <= check_range:
						cnt += 1
			return cnt >= cond_value
		Condition.BURDEN_IN_HAND:
			return ctx.actor_has_burden_in_hand()
		Condition.PLAYER_SHIELD_AT_LEAST:
			return ctx.caster != null and ctx.caster.shield >= cond_value
		Condition.PLAYER_HP_BELOW_PERCENT:
			return ctx.caster != null and ctx.caster.max_hp > 0 and (float(ctx.caster.hp) / float(ctx.caster.max_hp) * 100.0) <= float(cond_value)
		Condition.PLAYER_HAS_TEMP_HP:
			return ctx.caster != null and ctx.caster.temp_hp > 0
		Condition.UNIQUE_SINS_THIS_TURN_AT_LEAST:
			return ctx.unique_sins_played_this_turn >= cond_value
		Condition.MOVED_THIS_TURN_AT_LEAST:
			return ctx.caster != null and ctx.caster.hexes_moved_this_turn >= cond_value
	return false

func _cond_text() -> String:
	var sname: String = Card.SIN_NAMES.get(cond_sin, "Sin")
	match condition:
		Condition.DOMINANT_SIN:
			return "If your dominant Sin is %s" % sname
		Condition.LAST_CARD_COST_AT_LEAST:
			return "If your last card cost %d+" % cond_value
		Condition.LAST_CARD_WAS_SIN:
			return "If your last card was %s" % sname
		Condition.MIN_ENEMIES_IN_RANGE:
			return "If %d+ enemies within Rng %d" % [cond_value, check_range]
		Condition.BURDEN_IN_HAND:
			return "If you hold a Burden"
		Condition.PLAYER_SHIELD_AT_LEAST:
			return "If you have %d+ Shield" % cond_value
		Condition.PLAYER_HP_BELOW_PERCENT:
			return "If HP ≤ %d%%" % cond_value
		Condition.PLAYER_HAS_TEMP_HP:
			return "If you have Temp HP"
		Condition.UNIQUE_SINS_THIS_TURN_AT_LEAST:
			return "If %d+ distinct Sins played this turn" % cond_value
		Condition.MOVED_THIS_TURN_AT_LEAST:
			return "If you moved %d+ hexes this turn" % cond_value
	return "If condition met"

func _describe_list(effs: Array[Effect]) -> String:
	var parts: Array[String] = []
	for e in effs:
		if e != null:
			parts.append(e.get_description().trim_suffix("."))
	return "; ".join(parts)

func get_description() -> String:
	var txt := "%s: %s." % [_cond_text(), _describe_list(then_effects)]
	if not else_effects.is_empty():
		txt += " Otherwise: %s." % _describe_list(else_effects)
	return txt

func apply(ctx: EffectContext) -> bool:
	var met := _condition_met(ctx)
	var branch := then_effects if met else else_effects
	if met and not branch.is_empty():
		if ctx.caster != null and ctx.caster.has_method("_spawn_floating_text"):
			ctx.caster.call("_spawn_floating_text", "BONUS!", Color(1.0, 0.88, 0.30))
		if ctx.game_scene != null and ctx.game_scene.get("sfx") != null:
			ctx.game_scene.get("sfx").call("play", "power")
	for sub in branch:
		if sub == null:
			continue
		if sub.is_self_effect():
			var self_ctx := ctx.with_target(ctx.caster.board_pos, ctx.caster) if ctx.caster != null else ctx
			sub.apply(self_ctx)
		elif sub.target_type != null and sub.target_type.area_type != TargetType.AreaType.SINGLE and ctx.caster != null and ctx.board != null:
			var cells := sub.target_type.get_affected_cells(ctx.caster.board_pos, ctx.target_cell, ctx.board)
			for c in cells:
				var u := ctx.board.get_unit_at(c) as Unit
				var sub_ctx := ctx.with_target(c, u)
				if sub.requires_living_target():
					if not sub_ctx.has_living_target():
						continue
					if sub.target_type.type == TargetType.TargetCategory.ENEMY and sub_ctx.target_unit.is_player == ctx.caster.is_player:
						continue
				sub.apply(sub_ctx)
		else:
			if sub.requires_living_target():
				if not ctx.has_living_target():
					continue
				if sub.target_type != null and sub.target_type.type == TargetType.TargetCategory.ENEMY and ctx.caster != null and ctx.target_unit.is_player == ctx.caster.is_player:
					continue
			sub.apply(ctx)
	return true
