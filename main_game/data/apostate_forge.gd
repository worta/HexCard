extends RefCounted

class_name ApostateForge

const CRAFT_BUDGET: int = 10
const CARD_ID: StringName = &"apostate_grimoire"

const EFFECT_POOL: Array[Dictionary] = [
	{"type": "damage", "label": "Deal Damage", "value": 4, "step": 3, "range": 1, "area": 0, "pts": 2},
	{"type": "ranged_damage", "label": "Ranged Bolt", "value": 5, "step": 3, "range": 3, "area": 0, "pts": 4},
	{"type": "aoe_damage", "label": "Blast Wave", "value": 4, "step": 2, "range": 2, "area": 1, "pts": 5},
	{"type": "shield", "label": "Gain Shield", "value": 5, "step": 4, "range": 0, "area": 0, "pts": 2},
	{"type": "burn", "label": "Apply Burn", "value": 2, "step": 2, "range": 2, "area": 0, "pts": 2},
	{"type": "vulnerable", "label": "Apply Vulnerable", "value": 2, "step": 1, "range": 2, "area": 0, "pts": 3},
	{"type": "thorns", "label": "Gain Thorns", "value": 2, "step": 2, "range": 0, "area": 0, "pts": 3},
	{"type": "temp_hp", "label": "Gain Temp HP", "value": 5, "step": 4, "range": 0, "area": 0, "pts": 3},
	{"type": "move", "label": "Move", "value": 2, "step": 1, "range": 0, "area": 0, "pts": 2},
	{"type": "draw", "label": "Draw Cards", "value": 1, "step": 1, "range": 0, "area": 0, "pts": 3},
	{"type": "heal", "label": "Heal HP", "value": 4, "step": 3, "range": 0, "area": 0, "pts": 3},
	{"type": "strength", "label": "Gain Strength", "value": 1, "step": 1, "range": 0, "area": 0, "pts": 4},
]

static func roll_random_offer(count: int = 6, exclude_types: Array[String] = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for e in EFFECT_POOL:
		if not (str(e["type"]) in exclude_types):
			pool.append(e.duplicate(true))
	pool.shuffle()
	var out: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		out.append(pool[i])
	return out

static func format_spec(spec: Dictionary) -> String:
	var t := str(spec.get("type", ""))
	var v := int(spec.get("value", 0))
	var rng := int(spec.get("range", 0))
	match t:
		"damage":
			return "Deal %d dmg (Rng %d)" % [v, rng]
		"ranged_damage":
			return "Deal %d dmg (Rng %d)" % [v, rng]
		"aoe_damage":
			return "Deal %d AoE dmg (Rng %d, Rad 1)" % [v, rng]
		"shield":
			return "Gain %d Shield" % v
		"burn":
			return "Apply %d Burn (Rng %d)" % [v, rng]
		"vulnerable":
			return "Apply %d Vulnerable (Rng %d)" % [v, rng]
		"thorns":
			return "Gain %d Thorns" % v
		"temp_hp":
			return "Gain %d Temp HP" % v
		"move":
			return "Move %d" % v
		"draw":
			return "Draw %d" % v
		"heal":
			return "Heal %d" % v
		"strength":
			return "Gain %d Strength" % v
		_:
			return "%s (%d)" % [t, v]

static func upgrade_spec(spec: Dictionary) -> Dictionary:
	var s := spec.duplicate(true)
	var step := int(s.get("step", 1))
	s["value"] = int(s.get("value", 0)) + step
	return s

static func get_upgrade_soul_cost(upgrade_count: int) -> int:
	return 20 + upgrade_count * 15

static func _spec_to_effect(spec: Dictionary) -> Effect:
	var t := str(spec.get("type", ""))
	var v := int(spec.get("value", 1))
	var rng := int(spec.get("range", 1))
	match t:
		"damage", "ranged_damage":
			return Fx.damage(v, maxi(1, rng))
		"aoe_damage":
			return Fx.damage(v, maxi(1, rng), 0, TargetType.AreaType.RADIUS, 1)
		"shield":
			return Fx.shield(v)
		"burn":
			return Fx.burn(v, maxi(1, rng))
		"vulnerable":
			return Fx.vulnerable(v, maxi(1, rng))
		"thorns":
			return Fx.thorns(v)
		"temp_hp":
			return Fx.temp_hp(v)
		"move":
			return Fx.move(v)
		"draw":
			return Fx.draw(v)
		"heal":
			return Fx.heal(v)
		"strength":
			return Fx.strength(v)
		_:
			return Fx.shield(v)

static func build_card(specs: Array[Dictionary], card_name: String = "Apocrypha") -> Card:
	var effects: Array[Effect] = []
	var total_pts := 0
	for s in specs:
		effects.append(_spec_to_effect(s))
		total_pts += int(s.get("pts", 2))
	var sins: Array[int] = [Card.Sin.PRIDE, Card.Sin.ENVY]
	var c_cost := 1 if total_pts <= 8 else 2
	var c_weight := clampi(1 + int(floor(float(specs.size()) * 0.5)), 1, 3)
	var card := CardLibrary.make_card(
		card_name if card_name.strip_edges() != "" else "Apocrypha",
		c_cost,
		sins,
		effects,
		"Forged in heresy. Grows with each conquered layer.",
		"Forbidden",
		CARD_ID,
		c_weight
	)
	card.tags = ["Crafted"]
	return card

static func sync_card_to_deck(deck: Array[Card], specs: Array[Dictionary], card_name: String = "Apocrypha") -> Card:
	var built := build_card(specs, card_name)
	for i in range(deck.size()):
		if deck[i] != null and deck[i].get_effective_id() == CARD_ID:
			deck[i] = built
			return built
	deck.append(built)
	return built
