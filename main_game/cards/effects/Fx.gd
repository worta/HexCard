@tool
extends RefCounted

class_name Fx

static func move(steps: int) -> MoveSteps:
	var e := MoveSteps.new()
	e.max_steps = steps
	e.target_type = TargetType.make_move(steps)
	e.ai_info = Effect.AIInfo.MOVE
	return e

static func damage(
	amount: int,
	cell_range: int = 1,
	bonus_per_sin: int = 0,
	area: int = TargetType.AreaType.SINGLE,
	area_size: int = 0,
	bonus_per_unique_sin: int = 0,
	bonus_per_hp_lead: int = 0,
	hp_lead_step: int = 5,
	hits: int = 1,
	bonus_per_distance: int = 0,
	double_against_edge: bool = false,
	bonus_per_hand_weight: int = 0,
	double_at_hand_weight: int = 0,
	max_hp_percent: int = 0,
	bonus_per_step_moved: int = 0,
	lifesteal_percent: int = 0
) -> DamageEffect:
	var e := DamageEffect.new()
	e.amount = amount
	e.hits = hits
	e.bonus_per_sin_played = bonus_per_sin
	e.bonus_per_unique_sin = bonus_per_unique_sin
	e.bonus_per_enemy_hp_lead = bonus_per_hp_lead
	e.hp_lead_step = hp_lead_step
	e.bonus_per_distance = bonus_per_distance
	e.double_against_edge = double_against_edge
	e.bonus_per_hand_weight = bonus_per_hand_weight
	e.double_at_hand_weight = double_at_hand_weight
	e.max_hp_percent = max_hp_percent
	e.bonus_per_step_moved = bonus_per_step_moved
	e.lifesteal_percent = lifesteal_percent
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.ATTACK
	return e

static func lifesteal_damage(amount: int, cell_range: int = 1, lifesteal_pct: int = 50, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> DamageEffect:
	return damage(amount, cell_range, 0, area, area_size, 0, 0, 5, 1, 0, false, 0, 0, 0, 0, lifesteal_pct)

static func damage_deck_sin(amount: int, cell_range: int, deck_sin_type: int, per_card: int = 1, area: int = TargetType.AreaType.SINGLE, area_size: int = 0, lifesteal_pct: int = 0) -> DamageEffect:
	var e := damage(amount, cell_range, 0, area, area_size, 0, 0, 5, 1, 0, false, 0, 0, 0, 0, lifesteal_pct)
	e.deck_sin_type = deck_sin_type
	e.bonus_per_deck_sin = per_card
	return e

static func damage_missing_hp(amount: int, cell_range: int, missing_hp_pct: int = 50, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> DamageEffect:
	var e := damage(amount, cell_range, 0, area, area_size)
	e.missing_hp_percent = missing_hp_pct
	return e

static func pull(distance: int = 2, cell_range: int = 4, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/PullEffect.gd").new()
	e.set("distance", distance)
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func swap(cell_range: int = 4) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/SwapEffect.gd").new()
	e.target_type = TargetType.make_enemy(cell_range)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func push(distance: int, cell_range: int = 1, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> PushEffect:
	var e := PushEffect.new()
	e.distance = distance
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func burn(stacks: int, cell_range: int = 1, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> BurnEffect:
	var e := BurnEffect.new()
	e.stacks = stacks
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func self_burn(stacks: int) -> BurnEffect:
	var e := BurnEffect.new()
	e.stacks = stacks
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func self_damage(amount: int) -> SelfDamageEffect:
	var e := SelfDamageEffect.new()
	e.amount = amount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func shield(
	amount: int,
	bonus_per_unique_sin: int = 0,
	bonus_per_hand_weight: int = 0,
	double_at_hand_weight: int = 0,
	bonus_per_step_moved: int = 0
) -> ShieldEffect:
	var e := ShieldEffect.new()
	e.amount = amount
	e.bonus_per_unique_sin = bonus_per_unique_sin
	e.bonus_per_hand_weight = bonus_per_hand_weight
	e.double_at_hand_weight = double_at_hand_weight
	e.bonus_per_step_moved = bonus_per_step_moved
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.DEFEND
	return e

static func heal(amount: int) -> HealEffect:
	var e := HealEffect.new()
	e.amount = amount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func shield_deck_sin(amount: int, deck_sin_type: int, per_card: int = 1) -> ShieldEffect:
	var e := shield(amount)
	e.deck_sin_type = deck_sin_type
	e.bonus_per_deck_sin = per_card
	return e

static func shield_missing_hp(amount: int, missing_hp_pct: int = 50) -> ShieldEffect:
	var e := shield(amount)
	e.missing_hp_percent = missing_hp_pct
	return e

static func heal_deck_sin(amount: int, deck_sin_type: int, per_card: int = 1) -> HealEffect:
	var e := heal(amount)
	e.deck_sin_type = deck_sin_type
	e.bonus_per_deck_sin = per_card
	return e

static func strength(amount: int, duration: int = Effect.Duration.THIS_COMBAT) -> StrengthEffect:
	var e := StrengthEffect.new()
	e.amount = amount
	e.duration = duration
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func draw(count: int) -> DrawEffect:
	var e := DrawEffect.new()
	e.count = count
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func energy(amount: int) -> EnergyEffect:
	var e := EnergyEffect.new()
	e.amount = amount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func add_card(
	card_id: StringName,
	destination: int = AddCardEffect.Destination.HAND,
	count: int = 1,
	duration: int = Effect.Duration.THIS_COMBAT
) -> AddCardEffect:
	var e := AddCardEffect.new()
	e.card_id = card_id
	e.destination = destination
	e.count = count
	e.duration = duration
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func increase_weight(amount: int = 1, duration: int = Effect.Duration.THIS_COMBAT, target_hand: bool = false) -> IncreaseWeightEffect:
	var e := IncreaseWeightEffect.new()
	e.amount = amount
	e.duration = duration
	e.target_hand = target_hand
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func steal_souls(amount: int = 8) -> StealSoulsEffect:
	var e := StealSoulsEffect.new()
	e.amount = amount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func flee() -> FleeEffect:
	var e := FleeEffect.new()
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func buff_allies(shield_amount: int = 0, heal_amount: int = 0, strength_amount: int = 0) -> BuffAlliesEffect:
	var e := BuffAlliesEffect.new()
	e.shield_amount = shield_amount
	e.heal_amount = heal_amount
	e.strength_amount = strength_amount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func summon_enemy(kind: String = "husk", max_summons: int = 2) -> SummonEnemyEffect:
	var e := SummonEnemyEffect.new()
	e.summon_kind = kind
	e.max_summons = max_summons
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func shackle_break() -> ShackleBreakEffect:
	var e := ShackleBreakEffect.new()
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func unshackled_strike(shackled_dmg: int = 4, unleashed_dmg: int = 10, unleashed_move: int = 4, unleashed_retreat: int = 4) -> UnshackledStrikeEffect:
	var e := UnshackledStrikeEffect.new()
	e.shackled_damage = shackled_dmg
	e.unleashed_damage = unleashed_dmg
	e.unleashed_move = unleashed_move
	e.unleashed_retreat = unleashed_retreat
	e.target_type = TargetType.make_enemy(1)
	e.ai_info = Effect.AIInfo.ATTACK
	return e

static func coop(
	mode: int,
	desc: String,
	rng: int = 3,
	amount: int = 0,
	bonus: int = 0,
	shd: int = 0,
	heal_amt: int = 0,
	tmp: int = 0,
	str_amt: int = 0,
	elv: int = 0,
	thn: int = 0,
	tnt: int = 0,
	brn: int = 0,
	target_enemy: bool = false
) -> CoopAllyEffect:
	var e := CoopAllyEffect.new()
	e.mode = mode
	e.custom_desc = desc
	e.range_cells = rng
	e.amount = amount
	e.bonus_amount = bonus
	e.shield_amount = shd
	e.heal_amount = heal_amt
	e.temp_hp_amount = tmp
	e.strength_amount = str_amt
	e.elusive_amount = elv
	e.thorns_amount = thn
	e.taunt_amount = tnt
	e.burn_amount = brn
	e.target_type = TargetType.make_enemy(rng) if target_enemy else TargetType.make_self()
	e.ai_info = Effect.AIInfo.ATTACK if target_enemy else Effect.AIInfo.BUFF
	return e

static func tutor(source: int = TutorCardEffect.Source.DISCARD_PILE, filter: int = TutorCardEffect.Filter.HIGHEST_COST) -> TutorCardEffect:
	var e := TutorCardEffect.new()
	e.source = source
	e.filter = filter
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func next_card_mod(double_cast: bool = false, energy_discount: int = 0) -> NextCardModifierEffect:
	var e := NextCardModifierEffect.new()
	e.double_cast = double_cast
	e.energy_discount = energy_discount
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func betrayal(cell_range: int = 4) -> BetrayalEffect:
	var e := BetrayalEffect.new()
	e.target_type = TargetType.make_enemy(cell_range)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func steal_card(count: int = 1, cell_range: int = 4) -> StealCardEffect:
	var e := StealCardEffect.new()
	e.count = count
	e.target_type = TargetType.make_enemy(cell_range)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func transfer_debuffs(multiplier: int = 2, remove_from_self: bool = true, cell_range: int = 4) -> TransferDebuffsEffect:
	var e := TransferDebuffsEffect.new()
	e.multiplier = multiplier
	e.remove_from_self = remove_from_self
	e.target_type = TargetType.make_enemy(cell_range)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func power(power_type: int, amount: int = 1, duration: int = Effect.Duration.THIS_COMBAT) -> AddPowerEffect:
	var e := AddPowerEffect.new()
	e.power_type = power_type
	e.amount = amount
	e.duration = duration
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func devour(
	count: int = 1,
	shield_per_card: int = 0,
	strength_per_card: int = 0,
	energy_per_card: int = 0,
	draw_per_card: int = 0
) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/ExhaustCardEffect.gd").new()
	e.set("count", count)
	e.set("shield_per_card", shield_per_card)
	e.set("strength_per_card", strength_per_card)
	e.set("energy_per_card", energy_per_card)
	e.set("draw_per_card", draw_per_card)
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func temp_hp(amount: int = 8) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/TempHpEffect.gd").new()
	e.set("amount", amount)
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func soul_damage(
	base_damage: int,
	cell_range: int = 2,
	bonus_per_souls_step: int = 0,
	souls_step: int = 15,
	souls_cost: int = 0,
	bounty_souls: int = 0,
	area: int = TargetType.AreaType.SINGLE,
	area_size: int = 0
) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/SoulScaleDamageEffect.gd").new()
	e.set("base_damage", base_damage)
	e.set("bonus_per_souls_step", bonus_per_souls_step)
	e.set("souls_step", souls_step)
	e.set("souls_cost", souls_cost)
	e.set("bounty_souls", bounty_souls)
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.ATTACK
	return e

static func elusive(charges: int = 1) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/ElusiveEffect.gd").new()
	e.set("charges", charges)
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func thorns(amount: int = 4) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/ThornsEffect.gd").new()
	e.set("amount", amount)
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func taunt(turns: int = 2) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/TauntEffect.gd").new()
	e.set("turns", turns)
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e

static func vulnerable(turns: int = 2, cell_range: int = 2, area: int = TargetType.AreaType.SINGLE, area_size: int = 0) -> Effect:
	var e: Effect = preload("res://main_game/cards/effects/VulnerableEffect.gd").new()
	e.set("turns", turns)
	e.target_type = TargetType.make_enemy(cell_range, area, area_size)
	e.ai_info = Effect.AIInfo.DEBUFF
	return e

static func if_cond(
	condition: int,
	then_effects: Array[Effect],
	cond_sin: int = Card.Sin.WRATH,
	cond_value: int = 2,
	check_range: int = 2,
	else_effects: Array[Effect] = []
) -> ConditionalEffect:
	var e := ConditionalEffect.new()
	e.condition = condition
	e.cond_sin = cond_sin
	e.cond_value = cond_value
	e.check_range = check_range
	e.then_effects = then_effects
	e.else_effects = else_effects
	e.target_type = TargetType.make_self()
	e.ai_info = Effect.AIInfo.BUFF
	return e
