extends Node

class_name CardEffectHandler

func execute_card(
	card: Card,
	caster: Unit,
	target_cell: Vector2i,
	board: HexField,
	game_scene: Node,
	sins_played_this_turn: int,
	use_alt: bool = false,
	unique_sins_played_this_turn: int = 0,
	actor_ctx: Dictionary = {}
) -> bool:
	if card == null or caster == null or board == null:
		return false
	if card.tainted:
		return true

	var base_ctx := EffectContext.new(caster, board, target_cell, game_scene, sins_played_this_turn, card, unique_sins_played_this_turn, actor_ctx)
	var chosen_effects := card.get_effects_for_mode(use_alt)
	if chosen_effects.is_empty():
		return card.exhaust
	var any_applied := false

	var is_move_primary := card.get_highlight_kind_for_mode(use_alt) == &"move"
	var is_followup_phase: bool = bool(actor_ctx.get("followup_phase", false))
	var defer_targeted_to_followup: bool = (not is_followup_phase) and caster.is_player and is_move_primary and card.has_followup_after_move(use_alt)
	for eff in chosen_effects:
		if eff == null:
			continue
		if is_followup_phase:
			# Phase 2 of a [Move, Attack] card: MoveSteps and self-buffs already ran in Phase 1.
			if eff is MoveSteps or eff.is_self_effect():
				continue
		else:
			# Enemy AI handles movement steps before executing card effects;
			# for player [Attack, Move] cards, game_scene grants step-by-step _pending_move_steps afterward.
			if eff is MoveSteps and (not caster.is_player or not is_move_primary):
				continue
			# For player [Move, Attack] cards, defer targeted offensive effects to Phase 2 (after moving).
			if defer_targeted_to_followup and not (eff is MoveSteps) and not eff.is_self_effect():
				continue
		if eff.is_self_effect():
			var self_ctx := base_ctx.with_target(caster.board_pos, caster)
			if eff.apply(self_ctx):
				any_applied = true
			continue

		if eff.target_type != null and eff.target_type.area_type != TargetType.AreaType.SINGLE:
			var orig_size := eff.target_type.size
			if eff is DamageEffect:
				var str_step := (eff as DamageEffect).bonus_area_size_per_strength
				if str_step > 0 and caster.strength > 0:
					eff.target_type.size = orig_size + int(caster.strength / str_step)
			var cells := eff.target_type.get_affected_cells(caster.board_pos, target_cell, board)
			eff.target_type.size = orig_size
			for c in cells:
				var u := board.get_unit_at(c) as Unit
				var sub_ctx := base_ctx.with_target(c, u)
				if eff.requires_living_target():
					if not sub_ctx.has_living_target():
						continue
					if eff.target_type.type == TargetType.TargetCategory.ENEMY and sub_ctx.target_unit.is_player == caster.is_player:
						continue
				if eff.apply(sub_ctx):
					any_applied = true
			continue

		# Single-target effect
		var target_unit := board.get_unit_at(target_cell) as Unit
		var eff_ctx := base_ctx.with_target(target_cell, target_unit)
		if eff.requires_living_target():
			if not eff_ctx.has_living_target():
				continue
			if eff.target_type != null and eff.target_type.type == TargetType.TargetCategory.ENEMY and eff_ctx.target_unit.is_player == caster.is_player:
				continue
		if eff.apply(eff_ctx):
			any_applied = true

	return any_applied
