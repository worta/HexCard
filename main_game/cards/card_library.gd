@tool
extends RefCounted

class_name CardLibrary

const CARDS_DATA_DIR := "res://main_game/cards/data"

static func _load_art(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	return null

static func make_card(
	card_name: String,
	cost: int,
	sins: Array[int],
	effects: Array[Effect],
	flavor: String = "",
	rarity: String = "Common",
	card_id: StringName = &"",
	weight: int = 2,
	alt_effects: Array[Effect] = [],
	alt_label: String = "",
	art_path: String = "",
	exhaust: bool = false
) -> Card:
	var c := Card.new()
	c.name = card_name
	c.id = card_id if card_id != &"" else Card.slugify(card_name)
	c.cost = cost
	c.weight = weight
	c.sins = sins
	c.effects = effects
	c.alt_effects = alt_effects
	c.alt_label = alt_label
	c.flavor = flavor
	c.rarity = rarity
	c.exhaust = exhaust
	if art_path != "":
		c.texture = _load_art(art_path)
	return c

static func create_walk() -> Card:
	return make_card("Run", 1, [], [Fx.move(3)], "Sprint through ash and bone.", "Common", &"walk", 1)

static func create_strike() -> Card:
	return make_card("Strike", 1, [], [Fx.damage(6, 1)], "A desperate blow against the damned.", "Common", &"strike", 2, [Fx.move(2)], "Step (2)")

static func create_bolt() -> Card:
	return make_card("Bolt", 1, [], [Fx.damage(5, 3)], "A sharp shard loosed from afar.", "Common", &"bolt", 2, [Fx.move(1)], "Step (1)")

static func create_ward() -> Card:
	return make_card("Ward", 1, [Card.Sin.SLOTH], [Fx.shield(6)], "Let the blow slide past.", "Common", &"ward", 2, [Fx.move(1)], "Step (1)")

static func create_burden() -> Card:
	var c := make_card("Burden", 1, [Card.Sin.SLOTH], [], "Dead weight dragging down every step.", "Common", &"burden", 5)
	c.exhaust = true
	c.custom_description = "Burden: Dead weight. Exhaust."
	return c

static func create_obsession() -> Card:
	var c := make_card("Obsession", 1, [Card.Sin.LUST], [], "A haunting note that refuses to fade.", "Common", &"obsession", 0)
	c.exhaust = true
	c.custom_description = "Obsession: Weight 0. If left in hand at turn end, take 4 damage. Exhaust."
	return c

static func make_power_card(
	card_name: String,
	cost: int,
	sins: Array[int],
	power_type: int,
	amount: int,
	flavor: String,
	rarity: String,
	card_id: StringName,
	weight: int = 2
) -> Card:
	var c := make_card(card_name, cost, sins, [Fx.power(power_type, amount)], flavor, rarity, card_id, weight)
	c.exhaust = true
	c.tags = ["Power"]
	return c

static func make_purist_pride_card(
	card_name: String,
	cost: int,
	effects: Array[Effect],
	flavor: String,
	rarity: String,
	card_id: StringName,
	weight: int = 1,
	alt_effects: Array[Effect] = [],
	alt_label: String = "",
	is_power: bool = false
) -> Card:
	var c := make_card(card_name, cost, [Card.Sin.PRIDE], effects, flavor, rarity, card_id, weight, alt_effects, alt_label)
	c.pride_purist = true
	if is_power:
		c.exhaust = true
		c.tags = ["Power", "Purist"]
	else:
		c.tags = ["Purist"]
	return c

static func create_all_draftable_cards() -> Array[Card]:
	return [
		# LUST (light, nimble, charm/draw, Flow step-dancing, Elusive)
		make_card("Velvet Step", 1, [Card.Sin.LUST], [Fx.move(4), Fx.draw(1)], "Lilith smiles upon swift feet.", "Common", &"velvet_step", 0, [], "", "res://assets/card_art/velvet_step.jpg"),
		make_card("Siren's Kiss", 1, [Card.Sin.LUST, Card.Sin.WRATH], [Fx.damage(8, 3), Fx.burn(2, 3)], "Desire burns twice as deep.", "Rare", &"sirens_kiss", 1, [Fx.move(2)], "Step (2)"),
		make_card("Forbidden Lore", 0, [Card.Sin.LUST], [Fx.energy(1), Fx.draw(2)], "A secret whispered in the dark.", "Forbidden", &"forbidden_lore", 0),
		make_card("Skirmish Waltz", 1, [Card.Sin.LUST], [Fx.damage(7, 1), Fx.move(2)], "Strike on the beat, vanish before the turn.", "Common", &"skirmish_waltz", 1),
		make_card("Silk Feint", 0, [Card.Sin.LUST], [Fx.elusive(1), Fx.move(2), Fx.vulnerable(1, 3)], "A promise left hanging in empty air.", "Common", &"silk_feint", 0),
		make_card("Tempo Dance", 1, [Card.Sin.LUST], [Fx.shield(4, 0, 0, 0, 2)], "Every step weaves another ribbon of defense.", "Common", &"tempo_dance", 0, [Fx.move(3)], "Step (3)"),
		make_card("Beckoning Glance", 1, [Card.Sin.LUST], [Fx.pull(2, 4), Fx.move(1)], "Bring them close, then tease them back.", "Common", &"beckoning_glance", 1),
		make_card("Crescendo", 1, [Card.Sin.LUST], [Fx.damage(6, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 0, false, 0, 0, 0, 3), Fx.move(2)], "Spin through the embers until the music peaks.", "Rare", &"crescendo", 1),
		make_card("Phantom Partner", 1, [Card.Sin.LUST], [Fx.elusive(2), Fx.move(3), Fx.draw(1)], "They reach for your shadow; you are already behind them.", "Forbidden", &"phantom_partner", 0),

		# STATUS SYNERGY PACK (Thorns, Temp HP, Taunt, Vulnerable)
		# Thorns (4)
		make_card("Briar Mantle", 1, [Card.Sin.SLOTH], [Fx.shield(6), Fx.thorns(4)], "Rest wrapped in iron thorns.", "Common", &"briar_mantle", 2),
		make_card("Spiteful Hide", 1, [Card.Sin.WRATH, Card.Sin.SLOTH], [Fx.thorns(4), Fx.burn(2, 1, TargetType.AreaType.RING, 1)], "Every blow scorches the hand that strikes.", "Common", &"spiteful_hide", 2),
		make_card("Crown of Nails", 1, [Card.Sin.PRIDE], [Fx.thorns(6), Fx.shield(6), Fx.taunt(2), Fx.if_cond(ConditionalEffect.Condition.PLAYER_SHIELD_AT_LEAST, [Fx.strength(2, Effect.Duration.THIS_TURN)], Card.Sin.PRIDE, 6)], "Even suffering becomes a regalia.", "Rare", &"crown_of_nails", 1),
		make_card("Iron Maiden", 2, [Card.Sin.SLOTH, Card.Sin.WRATH], [Fx.shield(14), Fx.thorns(8)], "Let them break themselves against your stillness.", "Forbidden", &"iron_maiden", 4),
		# Temp HP (4)
		make_card("Flesh Cushion", 1, [Card.Sin.GLUTTONY], [Fx.temp_hp(8), Fx.shield(4)], "Thick rind, soft strike.", "Common", &"flesh_cushion", 2),
		make_card("Feasting Bulwark", 1, [Card.Sin.GLUTTONY, Card.Sin.SLOTH], [Fx.temp_hp(8), Fx.shield(8), Fx.if_cond(ConditionalEffect.Condition.BURDEN_IN_HAND, [Fx.temp_hp(6)], Card.Sin.SLOTH)], "Grow wide enough to swallow the blow.", "Common", &"feasting_bulwark", 3),
		make_card("Borrowed Vitality", 1, [Card.Sin.ENVY, Card.Sin.GLUTTONY], [Fx.temp_hp(12), Fx.draw(1)], "Skin stolen from someone who needed it less.", "Rare", &"borrowed_vitality", 1),
		make_card("Titan's Husk", 2, [Card.Sin.GLUTTONY, Card.Sin.PRIDE], [Fx.temp_hp(22), Fx.thorns(5)], "Tower over Hell on borrowed flesh.", "Forbidden", &"titans_husk", 4),
		# Taunt (4)
		make_card("Mocking Jeer", 0, [Card.Sin.ENVY], [Fx.taunt(2), Fx.shield(6), Fx.draw(1)], "All eyes on you—just as you wanted.", "Common", &"mocking_jeer", 0),
		make_card("Challenger's Roar", 1, [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.taunt(2), Fx.strength(1), Fx.shield(6)], "Come and prove yourself!", "Common", &"challengers_roar", 2),
		make_card("Stand My Ground", 1, [Card.Sin.PRIDE, Card.Sin.SLOTH], [Fx.taunt(2), Fx.shield(14), Fx.thorns(4)], "Let them come; none shall pass.", "Rare", &"stand_my_ground", 3),
		make_card("Defiant Gaze", 0, [Card.Sin.LUST, Card.Sin.PRIDE], [Fx.taunt(1), Fx.elusive(1), Fx.energy(1)], "Dare them to catch you.", "Rare", &"defiant_gaze", 0),
		# Vulnerable (5)
		make_card("Shatter Guard", 1, [Card.Sin.WRATH], [Fx.damage(6, 2), Fx.vulnerable(2, 2)], "Crack the shell before the killing blow.", "Common", &"shatter_guard", 2, [Fx.move(2)], "Step (2)"),
		make_card("Expose Weakness", 0, [Card.Sin.ENVY], [Fx.vulnerable(3, 4), Fx.if_cond(ConditionalEffect.Condition.LAST_CARD_WAS_SIN, [Fx.damage(4, 4)], Card.Sin.ENVY)], "Point at the seam where the armor splits.", "Common", &"expose_weakness", 0),
		make_card("Tempting Flaw", 1, [Card.Sin.LUST], [Fx.vulnerable(2, 3), Fx.damage(5, 3), Fx.move(1)], "Leave them breathless and wide open.", "Common", &"tempting_flaw", 1),
		make_card("Gilded Mark", 1, [Card.Sin.GREED], [Fx.vulnerable(2, 3), Fx.soul_damage(7, 3, 0, 15, 0, 10)], "Price their head and collect.", "Rare", &"gilded_mark", 1),
		make_card("Rending Shout", 2, [Card.Sin.WRATH], [Fx.vulnerable(3, 1, TargetType.AreaType.RING, 1), Fx.damage(8, 1, 0, TargetType.AreaType.RING, 1), Fx.push(2, 1, TargetType.AreaType.RING, 1), Fx.if_cond(ConditionalEffect.Condition.MIN_ENEMIES_IN_RANGE, [Fx.energy(1)], Card.Sin.WRATH, 2, 2)], "Shake the marrow loose in every foe around you.", "Rare", &"rending_shout", 3),
		# Cross-Sin Payoffs (3)
		make_card("Bloody Rebuke", 1, [Card.Sin.WRATH, Card.Sin.GLUTTONY], [Fx.temp_hp(6), Fx.thorns(4), Fx.vulnerable(1, 2)], "Bleed on me and regret it.", "Rare", &"bloody_rebuke", 2),
		make_card("False Idol", 1, [Card.Sin.ENVY, Card.Sin.PRIDE], [Fx.taunt(2), Fx.temp_hp(10), Fx.draw(1)], "Kneel before the wrong throne.", "Rare", &"false_idol", 1),
		make_card("Judgement of Thorns", 2, [Card.Sin.PRIDE, Card.Sin.WRATH], [Fx.thorns(8), Fx.vulnerable(3, 2, TargetType.AreaType.RADIUS, 1), Fx.damage(10, 2, 0, TargetType.AreaType.RADIUS, 1)], "A verdict carved in iron and blood.", "Forbidden", &"judgement_of_thorns", 2),

		# CROSS-SIN SYNERGY PACK (Lust×Greed, Gluttony×Wrath, Greed×Pride)
		# Lust × Greed (Featherweight Tempo)
		make_card("Velvet Heist", 0, [Card.Sin.LUST, Card.Sin.GREED], [Fx.draw(1), Fx.energy(1), Fx.move(2)], "Take the purse, leave only a breeze.", "Common", &"velvet_heist", 0),
		make_card("Dancer's Cutpurse", 1, [Card.Sin.LUST, Card.Sin.GREED], [Fx.soul_damage(5, 1, 1, 20, 0, 12), Fx.move(2)], "A kiss to the pocket, a step out of reach.", "Rare", &"dancers_cutpurse", 0),
		make_card("Silver Slip", 0, [Card.Sin.LUST, Card.Sin.GREED], [Fx.elusive(1), Fx.shield(4, 0, 0, 0, 2), Fx.draw(1)], "Too sleek to hold, too expensive to chase.", "Rare", &"silver_slip", 0),
		# Gluttony × Wrath (Blood Feast)
		make_card("Blood Feast", 1, [Card.Sin.GLUTTONY, Card.Sin.WRATH], [Fx.self_damage(4), Fx.strength(2, Effect.Duration.THIS_COMBAT), Fx.temp_hp(10)], "Drink your own fury and grow twice as wide.", "Common", &"blood_feast", 2),
		make_card("Furnace Belly", 2, [Card.Sin.GLUTTONY, Card.Sin.WRATH], [Fx.damage(6, 1, 0, TargetType.AreaType.RADIUS, 1, 0, 0, 5, 1, 0, false, 0, 0, 20), Fx.burn(2, 1, TargetType.AreaType.RADIUS, 1)], "Crack the ribs and let the banquet burn.", "Rare", &"furnace_belly", 3),
		make_card("Ravenous Frenzy", 1, [Card.Sin.GLUTTONY, Card.Sin.WRATH], [Fx.devour(1, 0, 2, 1, 0), Fx.vulnerable(2, 2)], "Devour restraint; strike while they stagger.", "Forbidden", &"ravenous_frenzy", 1),
		# Greed × Pride (Gilded Throne)
		make_card("Gilded Throne", 1, [Card.Sin.GREED, Card.Sin.PRIDE], [Fx.shield(6), Fx.thorns(4), Fx.energy(1)], "Sit upon gold and dare the rabble to climb.", "Common", &"gilded_throne", 1),
		make_card("Sovereign's Tax", 1, [Card.Sin.GREED, Card.Sin.PRIDE], [Fx.soul_damage(8, 3, 1, 15, 0, 15), Fx.vulnerable(2, 3)], "All below owe tribute—paid in blood or coin.", "Rare", &"sovereigns_tax", 1, [Fx.move(2)], "Step (2)"),
		make_card("Royal Treasury", 2, [Card.Sin.GREED, Card.Sin.PRIDE], [Fx.soul_damage(16, 2, 1, 12, 0, 25, TargetType.AreaType.RADIUS, 1), Fx.temp_hp(10)], "Spend a kingdom's wrath and keep every coin.", "Forbidden", &"royal_treasury", 2),

		# SIN-FLAVORED DRAW PACK (1 per Sin)
		make_card("Siren's Beckon", 0, [Card.Sin.LUST], [Fx.draw(1), Fx.elusive(1), Fx.move(1), Fx.if_cond(ConditionalEffect.Condition.MOVED_THIS_TURN_AT_LEAST, [Fx.energy(1)], Card.Sin.LUST, 2)], "A teasing glance keeps you one step ahead.", "Common", &"sirens_beckon", 0),
		make_card("Greedy Gulp", 1, [Card.Sin.GLUTTONY], [Fx.temp_hp(6), Fx.draw(2), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HAS_TEMP_HP, [Fx.shield(4)])], "Stuff your pockets—and your sleeves.", "Common", &"greedy_gulp", 3),
		make_card("Bloody Insight", 0, [Card.Sin.WRATH], [Fx.self_damage(3), Fx.draw(2), Fx.strength(1, Effect.Duration.THIS_TURN), Fx.if_cond(ConditionalEffect.Condition.LAST_CARD_WAS_SIN, [Fx.strength(2, Effect.Duration.THIS_TURN)], Card.Sin.WRATH)], "Clear the head with a little blood.", "Common", &"bloody_insight", 1),
		make_card("Stolen Glance", 1, [Card.Sin.ENVY], [Fx.vulnerable(1, 4), Fx.draw(2), Fx.if_cond(ConditionalEffect.Condition.UNIQUE_SINS_THIS_TURN_AT_LEAST, [Fx.energy(1)], Card.Sin.ENVY, 2)], "Read their weakness; borrow their plans.", "Common", &"stolen_glance", 1),
		make_card("Golden Dividend", 1, [Card.Sin.GREED], [Fx.soul_damage(5, 3, 0, 15, 0, 8), Fx.draw(2), Fx.if_cond(ConditionalEffect.Condition.LAST_CARD_COST_AT_LEAST, [Fx.energy(1)], Card.Sin.GREED, 2)], "Every small cut pays compound interest.", "Common", &"golden_dividend", 1),
		make_card("Heavy Library", 1, [Card.Sin.SLOTH], [Fx.shield(8), Fx.draw(2), Fx.if_cond(ConditionalEffect.Condition.DOMINANT_SIN, [Fx.shield(6)], Card.Sin.SLOTH)], "Fill your arms until nothing can move you.", "Common", &"heavy_library", 4),
		make_card("Sovereign Decree", 1, [Card.Sin.PRIDE], [Fx.draw(2), Fx.shield(4), Fx.thorns(2), Fx.if_cond(ConditionalEffect.Condition.DOMINANT_SIN, [Fx.draw(1)], Card.Sin.PRIDE)], "Speak, and let the world deliver.", "Common", &"sovereign_decree", 1),

		# GLUTTONY (exhaust-payoff / devour, Temp HP, Max-HP scaling, sustain)
		make_card("Bitter Feast", 1, [Card.Sin.GLUTTONY], [Fx.heal(7), Fx.shield(4)], "Devour what little warmth remains.", "Common", &"bitter_feast", 3, [Fx.move(2)], "Step (2)", "res://assets/card_art/bitter_feast.jpg", true),
		make_card("Glutus' Banquet", 2, [Card.Sin.GLUTTONY], [Fx.temp_hp(14), Fx.strength(2), Fx.taunt(2)], "Step forward and dare them to feast upon steel.", "Rare", &"glutus_banquet", 4, [], "", "", true),
		make_card("Devour Soul", 2, [Card.Sin.GLUTTONY, Card.Sin.GREED], [Fx.soul_damage(12, 2, 0, 15, 0, 15), Fx.temp_hp(10)], "Nothing goes to waste—not flesh, not gold.", "Rare", &"devour_soul", 3),
		make_card("Digest the Burden", 1, [Card.Sin.GLUTTONY, Card.Sin.SLOTH], [Fx.devour(1, 10, 0, 1, 0), Fx.if_cond(ConditionalEffect.Condition.BURDEN_IN_HAND, [Fx.heal(5)], Card.Sin.GLUTTONY)], "Swallow the weight and turn it to iron.", "Common", &"digest_the_burden", 2),
		make_card("Bottomless Maw", 1, [Card.Sin.GLUTTONY], [Fx.devour(1, 0, 2, 0, 1)], "Hunger consumes even your own choices.", "Rare", &"bottomless_maw", 3),
		make_card("Swollen Flesh", 1, [Card.Sin.GLUTTONY], [Fx.temp_hp(10), Fx.thorns(2)], "Borrowed girth bristles with hidden spines.", "Common", &"swollen_flesh", 3),
		make_card("Bloated Body Slam", 2, [Card.Sin.GLUTTONY], [Fx.damage(4, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 0, false, 0, 0, 25)], "Every ounce becomes a battering ram.", "Rare", &"bloated_body_slam", 4, [Fx.move(1)], "Step (1)"),
		make_card("Gorge on Cinders", 1, [Card.Sin.GLUTTONY, Card.Sin.WRATH], [Fx.damage(8, 1), Fx.temp_hp(6), Fx.if_cond(ConditionalEffect.Condition.MIN_ENEMIES_IN_RANGE, [Fx.temp_hp(8)], Card.Sin.GLUTTONY, 2, 2)], "Bite deep; burn warmer.", "Common", &"gorge_on_cinders", 2, [Fx.move(2)], "Step (2)"),
		make_card("Insatiable Tithe", 0, [Card.Sin.GLUTTONY, Card.Sin.GREED], [Fx.devour(1, 0, 0, 2, 1)], "Always room for one more coin.", "Rare", &"insatiable_tithe", 1),
		make_card("Feast of Ash", 2, [Card.Sin.GLUTTONY], [Fx.temp_hp(16), Fx.damage(6, 1, 0, TargetType.AreaType.RADIUS, 1, 0, 0, 5, 1, 0, false, 0, 0, 20)], "Bloat beyond reason, then rupture.", "Forbidden", &"feast_of_ash", 4),

		# WRATH (multi-hit, strength, AoE, self-damage, burn)
		make_card("Hellfire Cleave", 1, [Card.Sin.WRATH], [Fx.damage(10, 1), Fx.push(1, 1)], "Swing until nothing moves.", "Common", &"hellfire_cleave", 3, [Fx.move(2)], "Step (2)", "res://assets/card_art/hellfire_cleave.jpg"),
		make_card("Incendio's Lash", 2, [Card.Sin.WRATH], [Fx.damage(12, 2), Fx.burn(3, 2)], "Ignite the very air.", "Rare", &"incendios_lash", 3, [Fx.move(2)], "Step (2)"),
		make_card("Fury Unbound", 1, [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.damage(7, 2, 3)], "Every sin feeds the flame.", "Forbidden", &"fury_unbound", 1),
		# (a) Multiple attacks
		make_card("Flurry of Ash", 1, [Card.Sin.WRATH], [Fx.damage(4, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 3), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HP_BELOW_PERCENT, [Fx.draw(1)], Card.Sin.WRATH, 60)], "Three cuts before the smoke clears.", "Common", &"flurry_of_ash", 2, [Fx.move(2)], "Step (2)"),
		make_card("Twin Embers", 1, [Card.Sin.WRATH], [Fx.damage(5, 2, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 2), Fx.burn(1, 2)], "Strike twice, leave cinders.", "Rare", &"twin_embers", 1, [Fx.move(2)], "Step (2)"),
		# (b) Strength (this turn / this combat)
		make_card("Flash of Rage", 0, [Card.Sin.WRATH], [Fx.strength(3, Effect.Duration.THIS_TURN), Fx.draw(1)], "Burn bright, burn brief.", "Common", &"flash_of_rage", 0),
		make_card("Kindle Fury", 1, [Card.Sin.WRATH], [Fx.strength(2, Effect.Duration.THIS_COMBAT), Fx.draw(1)], "Fan the embers until they roar.", "Rare", &"kindle_fury", 2),
		# (c) AoE attacks
		make_card("Cinder Nova", 1, [Card.Sin.WRATH], [Fx.damage(5, 2, 0, TargetType.AreaType.RADIUS, 1, 0, 0, 5, 2), Fx.burn(2, 2, TargetType.AreaType.RADIUS, 1)], "Twin flashes of ash across the circle.", "Rare", &"cinder_nova", 2),
		make_card("Scorching Arc", 1, [Card.Sin.WRATH], [Fx.damage(6, 2, 0, TargetType.AreaType.LINE, 3, 0, 0, 5, 1, 0, false, 0, 0, 0, 2), Fx.push(1, 2, TargetType.AreaType.LINE, 3)], "A driving slash that knocks the line back.", "Common", &"scorching_arc", 2, [Fx.move(2)], "Step (2)"),
		make_card("Ring of Fire", 2, [Card.Sin.WRATH], [Fx.damage(12, 1, 0, TargetType.AreaType.RING, 1), Fx.burn(3, 1, TargetType.AreaType.RING, 1)], "None may stand beside your wrath.", "Forbidden", &"ring_of_fire", 3),
		make_card("Sweeping Cleave", 1, [Card.Sin.WRATH, Card.Sin.GLUTTONY], [Fx.damage(6, 1, 0, TargetType.AreaType.CONE, 1, 0, 0, 5, 1, 0, false, 0, 0, 10), Fx.heal(3)], "Catch every foe crowding your flank.", "Common", &"sweeping_cleave", 2, [Fx.move(2)], "Step (2)"),
		make_card("Pin to the Wall", 2, [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.damage(9, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 0, true), Fx.push(1, 1)], "Nowhere left to retreat.", "Rare", &"pin_to_the_wall", 2, [Fx.move(2)], "Step (2)"),
		make_card("Hook of Greed", 1, [Card.Sin.GREED, Card.Sin.LUST], [Fx.pull(2, 4), Fx.vulnerable(2, 4), Fx.draw(1)], "Expose their flaw and reel it in.", "Common", &"hook_of_greed", 1, [Fx.move(2)], "Step (2)"),
		make_card("Velvet Exchange", 1, [Card.Sin.LUST, Card.Sin.ENVY], [Fx.swap(4)], "Step into their shadow; leave them in yours.", "Rare", &"velvet_exchange", 0, [Fx.move(2)], "Step (2)"),
		make_card("Longshot Malice", 1, [Card.Sin.ENVY, Card.Sin.WRATH], [Fx.damage(5, 4, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 3, false)], "Cruelty hits hardest from afar.", "Rare", &"longshot_malice", 1, [Fx.move(2)], "Step (2)"),
		# (d) Self-damage
		make_card("Blood Sacrifice", 0, [Card.Sin.WRATH], [Fx.self_damage(5), Fx.energy(2), Fx.strength(2, Effect.Duration.THIS_TURN)], "Pain is just fuel.", "Rare", &"blood_sacrifice", 1),
		make_card("Reckless Cleave", 1, [Card.Sin.WRATH], [Fx.damage(15, 1), Fx.push(1, 1), Fx.self_damage(4), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HP_BELOW_PERCENT, [Fx.strength(3, Effect.Duration.THIS_TURN)], Card.Sin.WRATH, 50)], "Swing hard enough to tear yourself open.", "Common", &"reckless_cleave", 2, [Fx.move(2)], "Step (2)"),
		# (e) Burn
		make_card("Cauterize", 1, [Card.Sin.WRATH], [Fx.burn(4, 3), Fx.heal(3)], "Close the wound with worse fire.", "Common", &"cauterize", 1, [Fx.move(2)], "Step (2)"),
		make_card("Pyre Ignition", 2, [Card.Sin.WRATH], [Fx.burn(5, 2, TargetType.AreaType.RADIUS, 1), Fx.damage(6, 2, 0, TargetType.AreaType.RADIUS, 1, 0, 0, 5, 2)], "Turn every soul nearby into a torch.", "Forbidden", &"pyre_ignition", 3),

		# ENVY (light ranged pokes, tempo, versatile, Sin-ful, betrayal, theft, debuff transfer)
		make_card("Green Gaze", 1, [Card.Sin.ENVY], [Fx.damage(7, 4), Fx.shield(4), Fx.vulnerable(1, 4)], "Covet their strength and crack their guard.", "Common", &"green_gaze", 1, [Fx.move(2)], "Step (2)"),
		make_card("Stolen Grace", 1, [Card.Sin.ENVY, Card.Sin.LUST], [Fx.move(3), Fx.strength(1), Fx.draw(1)], "Malifis wears a thousand faces.", "Rare", &"stolen_grace", 0),
		# (1) Sin-ful: scales with distinct kinds of Sin played this turn
		make_card("Covetous Mirror", 1, [Card.Sin.ENVY], [Fx.damage(5, 3, 0, TargetType.AreaType.SINGLE, 0, 4)], "Every sin you wear reflects sharper.", "Common", &"covetous_mirror", 1, [Fx.move(2)], "Step (2)", "res://assets/card_art/covetous_mirror.jpg"),
		make_card("Hollow Echo", 1, [Card.Sin.ENVY], [Fx.shield(6, 5), Fx.draw(1), Fx.if_cond(ConditionalEffect.Condition.UNIQUE_SINS_THIS_TURN_AT_LEAST, [Fx.temp_hp(6)], Card.Sin.ENVY, 3)], "Imitation is the cruelest shield.", "Rare", &"hollow_echo", 1),
		# (2) Betrayal & Card Theft
		make_card("Turn Against", 2, [Card.Sin.ENVY], [Fx.betrayal(4)], "Whisper a sweeter lie to their side.", "Rare", &"turn_against", 2, [Fx.move(2)], "Step (2)"),
		make_card("Pilfered Will", 1, [Card.Sin.ENVY], [Fx.steal_card(1, 4)], "What is theirs was always meant for you.", "Rare", &"pilfered_will", 0, [Fx.move(2)], "Step (2)"),
		# (3) Self-Debuff & Multiplied Copy / Transfer
		make_card("Seething Jealousy", 0, [Card.Sin.ENVY], [Fx.self_burn(2), Fx.energy(1), Fx.draw(1)], "Let the venom simmer before you share it.", "Common", &"seething_jealousy", 0),
		make_card("Spiteful Reflection", 1, [Card.Sin.ENVY], [Fx.transfer_debuffs(2, false, 4)], "Keep the wound; double it upon them.", "Rare", &"spiteful_reflection", 1, [Fx.move(2)], "Step (2)"),
		make_card("Bitter Transference", 1, [Card.Sin.ENVY], [Fx.transfer_debuffs(3, true, 4)], "Give back three times what you endured.", "Forbidden", &"bitter_transference", 2, [Fx.move(2)], "Step (2)"),
		# (4) Two-Sin Envy cards for every other Sin
		make_card("Blood Envy", 1, [Card.Sin.WRATH, Card.Sin.ENVY], [Fx.damage(7, 2, 0, TargetType.AreaType.SINGLE, 0, 0, 2, 5)], "Despise the strong; cut them down to size.", "Rare", &"blood_envy", 2, [Fx.move(2)], "Step (2)"),
		make_card("Borrowed Allure", 1, [Card.Sin.LUST, Card.Sin.ENVY], [Fx.steal_card(1, 4), Fx.move(2)], "Charm the prize straight from their grip.", "Rare", &"borrowed_allure", 0),
		make_card("Feast of Rivals", 1, [Card.Sin.GLUTTONY, Card.Sin.ENVY], [Fx.damage(6, 2), Fx.heal(6)], "Their vitality tastes sweeter than your own.", "Common", &"feast_of_rivals", 2, [Fx.move(2)], "Step (2)", "", true),
		make_card("Usurer's Envy", 0, [Card.Sin.GREED, Card.Sin.ENVY], [Fx.self_burn(2), Fx.energy(2), Fx.draw(1)], "A burning debt spent all at once.", "Rare", &"usurers_envy", 1),
		make_card("Shared Torpor", 1, [Card.Sin.SLOTH, Card.Sin.ENVY], [Fx.shield(8), Fx.transfer_debuffs(2, false, 4)], "Why suffer alone beneath the mire?", "Common", &"shared_torpor", 3),
		make_card("Usurp the Crown", 2, [Card.Sin.PRIDE, Card.Sin.ENVY], [Fx.damage(10, 2, 0, TargetType.AreaType.SINGLE, 0, 4), Fx.strength(1)], "If you cannot serve the throne, take it.", "Forbidden", &"usurp_the_crown", 2),

		# GREED (ultra-light energy gain, draw, Souls-scaling & Bounty)
		make_card("Gilded Tribute", 0, [Card.Sin.GREED], [Fx.energy(2), Fx.draw(1)], "Spend gold now, bleed later.", "Rare", &"gilded_tribute", 0),
		make_card("Midas' Toll", 1, [Card.Sin.GREED], [Fx.damage(8, 2), Fx.energy(1)], "Everything has a price.", "Common", &"midas_toll", 1, [Fx.move(2)], "Step (2)", "res://assets/card_art/midas_toll.jpg"),
		make_card("Gilded Knuckles", 1, [Card.Sin.GREED], [Fx.soul_damage(6, 1, 1, 20, 0, 0), Fx.if_cond(ConditionalEffect.Condition.DOMINANT_SIN, [Fx.damage(5, 1)], Card.Sin.GREED)], "Every coin adds weight to the fist.", "Common", &"gilded_knuckles", 1, [Fx.move(2)], "Step (2)"),
		make_card("Soul Ransom", 1, [Card.Sin.GREED], [Fx.soul_damage(18, 3, 0, 15, 8, 0)], "Pay the ferryman to claim them early.", "Rare", &"soul_ransom", 1, [Fx.move(2)], "Step (2)"),
		make_card("Collector's Cut", 1, [Card.Sin.GREED], [Fx.soul_damage(8, 2, 0, 15, 0, 12), Fx.if_cond(ConditionalEffect.Condition.LAST_CARD_WAS_SIN, [Fx.draw(1)], Card.Sin.LUST)], "A tidy profit on every fall.", "Common", &"collectors_cut", 1, [Fx.move(2)], "Step (2)"),
		make_card("Sleight of Coin", 0, [Card.Sin.GREED], [Fx.draw(2), Fx.devour(1)], "Keep the glint; toss the dross.", "Common", &"sleight_of_coin", 0),
		make_card("Hoarder's Toll", 2, [Card.Sin.GREED], [Fx.soul_damage(8, 2, 1, 15, 0, 20)], "Interest compounds in blood.", "Rare", &"hoarders_toll", 2, [Fx.move(2)], "Step (2)"),
		make_card("Golden Snare", 1, [Card.Sin.GREED, Card.Sin.LUST], [Fx.pull(2, 4), Fx.soul_damage(5, 4, 0, 15, 0, 10)], "Hook the prize before it slips away.", "Common", &"golden_snare", 1, [Fx.move(2)], "Step (2)"),
		make_card("Midas' Reckoning", 2, [Card.Sin.GREED], [Fx.soul_damage(24, 2, 0, 15, 15, 15, TargetType.AreaType.RADIUS, 1)], "Buy the whole chamber in gold and ash.", "Forbidden", &"midas_reckoning", 2),

		# SLOTH (heavy shield, stall, weight growth, burdens, rest)
		make_card("Iron Apathy", 1, [Card.Sin.SLOTH], [Fx.shield(12), Fx.taunt(1)], "Refuse to care, draw their blows, refuse to fall.", "Common", &"iron_apathy", 4, [Fx.move(1)], "Step (1)", "res://assets/card_art/iron_apathy.jpg"),
		make_card("Torporus' Veil", 2, [Card.Sin.SLOTH, Card.Sin.ENVY], [Fx.shield(14), Fx.elusive(1), Fx.vulnerable(2, 2, TargetType.AreaType.RADIUS, 1)], "Time slows inside the mire—then slips away.", "Rare", &"torporus_veil", 4),
		# 1) Weight increases after each play for this combat
		make_card("Lead Foot", 1, [Card.Sin.SLOTH], [Fx.damage(9, 1), Fx.increase_weight(2), Fx.if_cond(ConditionalEffect.Condition.BURDEN_IN_HAND, [Fx.shield(8)], Card.Sin.SLOTH)], "Each swing drags you deeper into the mire.", "Common", &"lead_foot", 1, [Fx.move(2)], "Step (2)"),
		make_card("Heavy Slumber", 1, [Card.Sin.SLOTH], [Fx.shield(10), Fx.draw(1), Fx.increase_weight(2)], "Comfort grows heavier each time you linger.", "Common", &"heavy_slumber", 1),
		# 2) Strong effects that add a Burden to hand / deck / discard
		make_card("Drowsy Bargain", 0, [Card.Sin.SLOTH], [Fx.energy(2), Fx.draw(2), Fx.add_card(&"burden", AddCardEffect.Destination.HAND, 1)], "Take ease now; carry the weight later.", "Rare", &"drowsy_bargain", 1),
		make_card("Weighted Peace", 1, [Card.Sin.SLOTH], [Fx.shield(18), Fx.add_card(&"burden", AddCardEffect.Destination.DECK, 1)], "A heavy calm settles over your mind.", "Rare", &"weighted_peace", 2),
		make_card("Sinking Debt", 1, [Card.Sin.SLOTH], [Fx.damage(14, 2), Fx.add_card(&"burden", AddCardEffect.Destination.DISCARD, 1)], "Power borrowed from tomorrow's strength.", "Rare", &"sinking_debt", 2, [Fx.move(2)], "Step (2)"),
		# 3) Self-healing / rest themed cards
		make_card("Restful Pause", 1, [Card.Sin.SLOTH], [Fx.heal(9), Fx.shield(6), Fx.draw(1)], "Even Hell allows a brief breath.", "Common", &"restful_pause", 3, [], "", "", true),
		make_card("Still Waters", 2, [Card.Sin.SLOTH], [Fx.heal(14), Fx.draw(1), Fx.if_cond(ConditionalEffect.Condition.LAST_CARD_COST_AT_LEAST, [Fx.energy(1)], Card.Sin.SLOTH, 2)], "Rest beneath the quiet ash.", "Rare", &"still_waters", 4, [Fx.move(1)], "Step (1)", "", true),
		# 4) Very heavy high-damage card & hand-weight scaling payoffs
		make_card("Crushing Inertia", 2, [Card.Sin.SLOTH], [Fx.damage(24, 1), Fx.push(2, 1)], "When stillness finally falls, nothing remains.", "Forbidden", &"crushing_inertia", 7, [Fx.move(1)], "Step (1)", "res://assets/card_art/crushing_inertia.jpg"),
		make_card("Heavy Hand", 1, [Card.Sin.SLOTH], [Fx.damage(6, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 0, false, 1, 0), Fx.if_cond(ConditionalEffect.Condition.PLAYER_SHIELD_AT_LEAST, [Fx.damage(5, 1)], Card.Sin.SLOTH, 8)], "Let every burden guide the blow.", "Common", &"heavy_hand", 2, [Fx.move(2)], "Step (2)"),
		make_card("Avalanche of Sloth", 2, [Card.Sin.SLOTH], [Fx.damage(10, 2, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 1, 0, false, 1, 14)], "Carry enough dead weight and the whole mountain falls.", "Rare", &"avalanche_of_sloth", 4, [Fx.move(1)], "Step (1)"),
		make_card("Sunken Bastion", 1, [Card.Sin.SLOTH], [Fx.shield(6, 0, 1, 14)], "Too heavy to budge, too stubborn to break.", "Rare", &"sunken_bastion", 3),

		# PRIDE (commanding power, multi-stat, Vow of Pride purist cards)
		make_card("Crown's Decree", 2, [Card.Sin.PRIDE], [Fx.damage(14, 2), Fx.push(2, 2), Fx.if_cond(ConditionalEffect.Condition.PLAYER_SHIELD_AT_LEAST, [Fx.draw(1)], Card.Sin.PRIDE, 10)], "Kneel before your own ascent.", "Rare", &"crowns_decree", 3, [Fx.move(2)], "Step (2)", "res://assets/card_art/crowns_decree.jpg"),
		make_card("Hubris Mantle", 1, [Card.Sin.PRIDE], [Fx.shield(8), Fx.strength(2)], "No demon stands as tall.", "Forbidden", &"hubris_mantle", 2),
		make_purist_pride_card("Immaculate Blade", 1, [Fx.damage(16, 1), Fx.strength(1)], "Perfection tolerates no lesser alloy.", "Rare", &"immaculate_blade", 1, [Fx.move(2)], "Step (2)"),
		make_purist_pride_card("Sovereign's Grace", 1, [Fx.shield(14), Fx.draw(2), Fx.energy(1)], "Bend to nothing; ask for nothing.", "Rare", &"sovereigns_grace", 0),
		make_purist_pride_card("Unbowed Throne", 2, [Fx.power(AddPowerEffect.PowerType.ENERGY_EACH_TURN, 1), Fx.power(AddPowerEffect.PowerType.SHIELD_EACH_TURN, 4)], "The crown weighs nothing on a pure brow.", "Forbidden", &"unbowed_throne", 1, [], "", true),
		make_purist_pride_card("Peerless Verdict", 2, [Fx.damage(26, 2), Fx.push(2, 2)], "None may share the pedestal.", "Forbidden", &"peerless_verdict", 2, [Fx.move(2)], "Step (2)"),

		# --- POWER CARDS (exhaust on play; last for combat) ---
		make_power_card("Unyielding Shell", 1, [Card.Sin.SLOTH], AddPowerEffect.PowerType.SHIELD_EACH_TURN, 5, "Stillness hardens into iron.", "Rare", &"unyielding_shell", 3),
		make_power_card("Mirror Aegis", 2, [Card.Sin.SLOTH, Card.Sin.PRIDE], AddPowerEffect.PowerType.THORNS_ON_BLOCK, 1, "Every blow answers itself.", "Rare", &"mirror_aegis", 3),
		make_power_card("Silken Larceny", 1, [Card.Sin.ENVY, Card.Sin.LUST], AddPowerEffect.PowerType.FREE_STOLEN_CARDS, 1, "Taken power weighs nothing.", "Rare", &"silken_larceny", 1),
		make_power_card("Fleet Footwork", 1, [Card.Sin.LUST], AddPowerEffect.PowerType.FREE_MOVE_EACH_TURN, 2, "Never stand where the blade falls.", "Rare", &"fleet_footwork", 0),
		make_power_card("Relentless Pursuit", 2, [Card.Sin.WRATH, Card.Sin.PRIDE], AddPowerEffect.PowerType.EXTRA_TURN_ON_KILL, 1, "One fall feeds the next.", "Forbidden", &"relentless_pursuit", 2),
		make_power_card("Seething Brands", 1, [Card.Sin.WRATH], AddPowerEffect.PowerType.BURN_ON_HIT, 2, "Let every strike leave cinders.", "Rare", &"seething_brands", 2),
		make_power_card("Endless Appetite", 2, [Card.Sin.GLUTTONY], AddPowerEffect.PowerType.HEAL_EACH_TURN, 4, "The flesh remembers how to mend.", "Rare", &"endless_appetite", 3),
		make_power_card("Golden Hoard", 2, [Card.Sin.GREED], AddPowerEffect.PowerType.ENERGY_EACH_TURN, 1, "Coin breeds coin below.", "Forbidden", &"golden_hoard", 1),
		make_power_card("Velvet Ledger", 1, [Card.Sin.LUST, Card.Sin.GREED], AddPowerEffect.PowerType.DRAW_EACH_TURN, 1, "Always another secret waiting.", "Rare", &"velvet_ledger", 1),
		make_power_card("Crown of Many Sins", 2, [Card.Sin.ENVY, Card.Sin.PRIDE], AddPowerEffect.PowerType.STRENGTH_ON_SIN_VARIETY, 2, "Seven vices, one sovereign.", "Forbidden", &"crown_of_many_sins", 2),

		# --- 20 POSITIONING & GROUND-TARGETED AOE CARDS ---
		# Lust (3)
		make_card("Magnetic Embrace", 1, [Card.Sin.LUST], [Fx.pull(2, 3, TargetType.AreaType.RADIUS, 1), Fx.vulnerable(1, 3, TargetType.AreaType.RADIUS, 1)], "Draw them close enough to break.", "Common", &"magnetic_embrace", 2),
		make_card("Crimson Waltz", 1, [Card.Sin.LUST], [Fx.damage(7, 2, 0, TargetType.AreaType.LINE, 3), Fx.vulnerable(1, 2, TargetType.AreaType.LINE, 3)], "A red ribbon across every throat in line.", "Rare", &"crimson_waltz", 1, [Fx.move(2)], "Step (2)"),
		make_card("Siren's Vortex", 2, [Card.Sin.LUST], [Fx.pull(2, 3, TargetType.AreaType.RADIUS, 2), Fx.damage(6, 3, 0, TargetType.AreaType.RADIUS, 2)], "Every heart spirals inward.", "Forbidden", &"sirens_vortex", 2),
		# Gluttony (3)
		make_card("Maw of the Abyss", 2, [Card.Sin.GLUTTONY], [Fx.pull(2, 3, TargetType.AreaType.RADIUS, 1), Fx.damage(8, 3, 0, TargetType.AreaType.RADIUS, 1), Fx.heal(4)], "Drag them into the waiting gullet.", "Rare", &"maw_of_the_abyss", 3),
		make_card("Fetid Spore Cloud", 1, [Card.Sin.GLUTTONY], [Fx.burn(3, 3, TargetType.AreaType.RADIUS, 1), Fx.vulnerable(2, 3, TargetType.AreaType.RADIUS, 1)], "Spores cling to everyone in the hollow.", "Common", &"fetid_spore_cloud", 2),
		make_card("Gorging Slam", 2, [Card.Sin.GLUTTONY], [Fx.damage(10, 2, 0, TargetType.AreaType.RADIUS, 1, 0, 0, 5, 1, 0, false, 0, 0, 15), Fx.push(1, 2, TargetType.AreaType.RADIUS, 1)], "Drop the full weight of hunger.", "Forbidden", &"gorging_slam", 4),
		# Wrath (3)
		make_card("Hellfire Barrage", 2, [Card.Sin.WRATH], [Fx.damage(9, 3, 0, TargetType.AreaType.RADIUS, 1), Fx.burn(3, 3, TargetType.AreaType.RADIUS, 1)], "Rain cinders on the chosen hex.", "Rare", &"hellfire_barrage", 3),
		make_card("Cinder Cone", 1, [Card.Sin.WRATH], [Fx.damage(7, 2, 0, TargetType.AreaType.CONE, 1), Fx.burn(2, 2, TargetType.AreaType.CONE, 1)], "Sweep the arc in roaring flame.", "Common", &"cinder_cone", 2),
		make_card("Scorched Line", 1, [Card.Sin.WRATH], [Fx.damage(8, 1, 0, TargetType.AreaType.LINE, 4), Fx.burn(2, 1, TargetType.AreaType.LINE, 4)], "One straight scar through four hexes.", "Common", &"scorched_line", 2),
		# Envy (3)
		make_card("Shared Jealousy", 1, [Card.Sin.ENVY], [Fx.vulnerable(2, 3, TargetType.AreaType.RADIUS, 2)], "Make them all resent each other's armor.", "Rare", &"shared_jealousy", 1),
		make_card("Green Lash", 1, [Card.Sin.ENVY], [Fx.damage(8, 2, 0, TargetType.AreaType.LINE, 3), Fx.pull(1, 2, TargetType.AreaType.LINE, 3)], "Yank every rival down the line.", "Common", &"green_lash", 2),

		# --- TUTOR / RECURSION & BIG PAYOFF CARDS ---
		make_card("Echo of Ash", 0, [Card.Sin.SLOTH, Card.Sin.ENVY], [Fx.tutor(TutorCardEffect.Source.DISCARD_PILE, TutorCardEffect.Filter.HIGHEST_COST)], "What fell once rises heavier.", "Common", &"echo_of_ash", 0),
		make_card("Whispered Name", 1, [Card.Sin.LUST, Card.Sin.PRIDE], [Fx.tutor(TutorCardEffect.Source.DRAW_PILE, TutorCardEffect.Filter.RARE_OR_FORBIDDEN), Fx.draw(1)], "Call the strongest verse straight to your tongue.", "Rare", &"whispered_name", 0),
		make_card("Salvage the Ledger", 0, [Card.Sin.GREED], [Fx.tutor(TutorCardEffect.Source.DISCARD_PILE, TutorCardEffect.Filter.LAST_SIN), Fx.shield(4)], "Nothing spent is ever truly lost.", "Common", &"salvage_the_ledger", 1),
		make_card("Mirror of Excess", 2, [Card.Sin.ENVY, Card.Sin.PRIDE], [Fx.next_card_mod(true, 0)], "Say the word once; let the echo finish it.", "Forbidden", &"mirror_of_excess", 1),
		make_card("Overdue Tribute", 1, [Card.Sin.GREED, Card.Sin.WRATH], [Fx.next_card_mod(false, 2), Fx.draw(1)], "Cash the debt all at once.", "Rare", &"overdue_tribute", 1),

		# --- 7 THREE-ENERGY APEX CARDS (1 per Sin) ---
		make_card("Rapture in Motion", 3, [Card.Sin.LUST], [Fx.lifesteal_damage(16, 2, 50, TargetType.AreaType.ALL_IN_RANGE, 2), Fx.elusive(2), Fx.draw(2)], "Time itself lingers to watch her pass.", "Forbidden", &"rapture_in_motion", -1, [Fx.move(4)], "Step (4)"),
		make_card("World-Eater's Maw", 3, [Card.Sin.GLUTTONY], [Fx.pull(3, 4, TargetType.AreaType.RADIUS, 2), Fx.lifesteal_damage(18, 4, 50, TargetType.AreaType.RADIUS, 2), Fx.temp_hp(12)], "Why pick a morsel when the whole table fits?", "Forbidden", &"world_eaters_maw", 4),
		make_card("Cataclysm of Ash", 3, [Card.Sin.WRATH], [Fx.damage(26, 3, 0, TargetType.AreaType.RADIUS, 2), Fx.burn(5, 3, TargetType.AreaType.RADIUS, 2), Fx.self_burn(2)], "Leave nothing standing—not even the floor.", "Forbidden", &"cataclysm_of_ash", 3),
		make_card("Shattered Pantheon", 3, [Card.Sin.ENVY], [Fx.damage(18, 7, 0, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.vulnerable(3, 7, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.strength(2)], "If you cannot wear their crown, break every mirror in Hell.", "Forbidden", &"shattered_pantheon", 2),
		make_card("Imperial Ransom", 3, [Card.Sin.GREED], [Fx.soul_damage(16, 3, 2, 15, 0, 25, TargetType.AreaType.RADIUS, 1), Fx.shield(16), Fx.draw(1)], "Every soul has a price; pay it in blood.", "Forbidden", &"imperial_ransom", 2),
		make_card("Eon of Stone", 3, [Card.Sin.SLOTH], [Fx.shield(24, 0, 1, 14), Fx.thorns(6), Fx.damage(18, 2, 0, TargetType.AreaType.ALL_IN_RANGE, 2, 0, 0, 5, 1, 0, false, 1, 16)], "Wait long enough, and mountains fall on those who hurry.", "Forbidden", &"eon_of_stone", 6),
		make_purist_pride_card("Coronation of One", 3, [Fx.damage(30, 3, 0, TargetType.AreaType.LINE, 5), Fx.push(3, 3, TargetType.AreaType.LINE, 5), Fx.strength(3), Fx.shield(14)], "Step aside, or become the carpet.", "Forbidden", &"coronation_of_one", 2),

		# --- 20 MULTIPLAYER-ONLY CO-OP CARDS (tag: "Multiplayer") ---
		# Lust (3)
		_make_mp_card("Entangled Steps", 1, [Card.Sin.LUST], [Fx.coop(CoopAllyEffect.Mode.SWAP_LOWEST_ALLY, "Swap with the lowest-HP ally within 4 hexes; both gain Elusive 1.", 4, 0, 0, 0, 0, 0, 0, 1)], "One step together, neither caught.", "Rare", &"mp_entangled_steps", 1),
		_make_mp_card("Chorus of Desire", 1, [Card.Sin.LUST], [Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "You and allies within 3 hexes gain +6 Shield and +1 Strength.", 3, 0, 0, 6, 0, 0, 1)], "Move in harmony; strike as one.", "Common", &"mp_chorus_desire", 1),
		_make_mp_card("Partner's Waltz", 0, [Card.Sin.LUST], [Fx.coop(CoopAllyEffect.Mode.COND_NEAR_ALLY, "If an ally is within 2 hexes: gain Elusive 1 and Draw 1.", 2, 1, 0, 0, 0, 0, 0, 1), Fx.move(2)], "They lead, you vanish.", "Rare", &"mp_partners_waltz", 0),
		# Gluttony (3)
		_make_mp_card("Shared Feast", 1, [Card.Sin.GLUTTONY], [Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "You and allies within 3 hexes heal 6 HP.", 3, 0, 0, 0, 6)], "Pass the warmth before it fades.", "Common", &"mp_shared_feast", 2),
		_make_mp_card("Pass the Cup", 0, [Card.Sin.GLUTTONY], [Fx.coop(CoopAllyEffect.Mode.BUFF_OTHER_ALLIES, "Allies within 2 hexes gain +6 Temp HP.", 2, 0, 0, 0, 0, 6), Fx.heal(4)], "A cup poured for two.", "Rare", &"mp_pass_the_cup", 1),
		_make_mp_card("Feasting Circle", 2, [Card.Sin.GLUTTONY], [Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "All allies gain +10 Temp HP.", 9, 0, 0, 0, 0, 10), Fx.coop(CoopAllyEffect.Mode.DAMAGE_ADJ_TO_ALLIES, "Deal 8 dmg to every enemy adjacent to any ally.", 1, 8)], "Feed the table; devour the guests.", "Forbidden", &"mp_feasting_circle", 3),
		# Wrath (3)
		_make_mp_card("Pincer Strike", 1, [Card.Sin.WRATH], [Fx.coop(CoopAllyEffect.Mode.FLANK_BONUS_DAMAGE, "Deal 6 dmg (Rng 1). +6 bonus dmg if an ally is adjacent to the target!", 1, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0, true)], "Cut from both sides.", "Common", &"mp_pincer_strike", 2),
		_make_mp_card("Blood Oath", 1, [Card.Sin.WRATH], [Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "You and allies within 2 hexes gain +2 Strength and Thorns 3.", 2, 0, 0, 0, 0, 0, 2, 0, 3)], "Bleed together, burn brighter.", "Rare", &"mp_blood_oath", 2),
		_make_mp_card("Crossfire Barrage", 2, [Card.Sin.WRATH], [Fx.coop(CoopAllyEffect.Mode.DAMAGE_ADJ_TO_ALLIES, "Deal 10 dmg and Burn 2 to every enemy adjacent to any living ally.", 1, 10, 0, 0, 0, 0, 0, 0, 0, 0, 2)], "Light every blade at once.", "Forbidden", &"mp_crossfire_barrage", 3),
		# Envy (3)
		_make_mp_card("Borrowed Armor", 1, [Card.Sin.ENVY], [Fx.coop(CoopAllyEffect.Mode.COPY_SHIELD_TO_ALLIES, "Grant allies within 4 hexes Shield equal to 50% of yours (min 5).", 4, 50, 5)], "Why should only one wear iron?", "Common", &"mp_borrowed_armor", 1),
		_make_mp_card("Coordinated Jeer", 0, [Card.Sin.ENVY], [Fx.coop(CoopAllyEffect.Mode.VULN_NEAR_ALLIES, "Apply Vulnerable 2 to all enemies within 2 hexes of any ally.", 2, 2)], "Point out every crack together.", "Common", &"mp_coordinated_jeer", 0),
		_make_mp_card("Sympathetic Mirror", 1, [Card.Sin.ENVY], [Fx.coop(CoopAllyEffect.Mode.CLEANSE_ALLIES, "Cleanse Burn & Vulnerable from allies within 4 hexes; heal 4 per debuff.", 4, 0, 0, 0, 4)], "Carry each other's scars away.", "Rare", &"mp_sympathetic_mirror", 1),
		# Greed (3)
		_make_mp_card("Split the Pot", 0, [Card.Sin.GREED], [Fx.coop(CoopAllyEffect.Mode.SELF_PER_NEAR_ALLY, "Gain +4 Shield and +1 Strength per ally within 4 hexes.", 4, 0, 0, 4, 0, 0, 1)], "More hands, richer cut.", "Rare", &"mp_split_the_pot", 1),
		_make_mp_card("Bailout", 1, [Card.Sin.GREED], [Fx.coop(CoopAllyEffect.Mode.RESCUE_FAR_ALLY, "Pull the farthest ally 3 hexes closer and grant them +8 Shield.", 9, 3, 0, 8)], "Assets must be recovered.", "Common", &"mp_bailout", 1),
		_make_mp_card("Syndicate Tithe", 2, [Card.Sin.GREED], [Fx.coop(CoopAllyEffect.Mode.DAMAGE_ADJ_TO_ALLIES, "Deal 10 dmg to every enemy adjacent to any ally.", 1, 10), Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "All allies gain +8 Shield.", 9, 0, 0, 8)], "Every partner collects.", "Forbidden", &"mp_syndicate_tithe", 2),
		# Sloth (3)
		_make_mp_card("Phalanx Wall", 1, [Card.Sin.SLOTH], [Fx.coop(CoopAllyEffect.Mode.SELF_PER_NEAR_ALLY, "Gain +6 Shield per ally within 2 hexes.", 2, 0, 0, 6), Fx.coop(CoopAllyEffect.Mode.BUFF_OTHER_ALLIES, "Adjacent allies gain +8 Shield.", 1, 0, 0, 8)], "Stillness, shoulder to shoulder.", "Common", &"mp_phalanx_wall", 3),
		_make_mp_card("Hold the Line", 1, [Card.Sin.SLOTH], [Fx.coop(CoopAllyEffect.Mode.SELF_PER_NEAR_ALLY, "Gain Taunt 2, Thorns 4, and +5 Shield per living ally.", 9, 0, 0, 5, 0, 0, 0, 0, 4, 2)], "Break against me instead.", "Rare", &"mp_hold_the_line", 3),
		_make_mp_card("Shared Slumber", 2, [Card.Sin.SLOTH], [Fx.coop(CoopAllyEffect.Mode.BUFF_NEAR_ALLIES, "All allies gain +14 Shield.", 9, 0, 0, 14), Fx.coop(CoopAllyEffect.Mode.CLEANSE_ALLIES, "Cleanse Burn & Vulnerable from all allies.", 9, 0, 0, 0, 0)], "Rest beneath the iron veil.", "Forbidden", &"mp_shared_slumber", 4),
		# Pride (2)
		_make_mp_card("Stand Behind Me", 1, [Card.Sin.PRIDE], [Fx.coop(CoopAllyEffect.Mode.SWAP_LOWEST_ALLY, "Swap with the lowest-HP ally within 4 hexes, grant them +10 Shield, gain Taunt 2.", 4, 0, 0, 10, 0, 0, 0, 0, 0, 2)], "A sovereign never yields the front.", "Rare", &"mp_stand_behind_me", 2),
		_make_mp_card("Unified Verdict", 2, [Card.Sin.PRIDE], [Fx.coop(CoopAllyEffect.Mode.VERDICT_PER_ALLY, "Deal 8 dmg (Rng 3) + 6 bonus dmg per ally within 3 hexes of you.", 3, 8, 6, 0, 0, 0, 0, 0, 0, 0, 0, true)], "Judged by the whole court.", "Forbidden", &"mp_unified_verdict", 3),
		make_card("Hollow Exposure", 2, [Card.Sin.ENVY], [Fx.vulnerable(3, 4, TargetType.AreaType.RADIUS, 1), Fx.burn(3, 4, TargetType.AreaType.RADIUS, 1), Fx.draw(1)], "Lay bare every flaw at once.", "Forbidden", &"hollow_exposure", 2),
		# Greed (3)
		make_card("Gilded Dragnet", 1, [Card.Sin.GREED], [Fx.pull(2, 3, TargetType.AreaType.RADIUS, 1), Fx.soul_damage(4, 3, 1, 20, 0, 0, TargetType.AreaType.RADIUS, 1)], "Every stray debtor gets hauled in.", "Rare", &"gilded_dragnet", 2),
		make_card("Coin Tempest", 2, [Card.Sin.GREED], [Fx.soul_damage(9, 2, 1, 12, 0, 0, TargetType.AreaType.RING, 2)], "Shrapnel of gold ringing outward.", "Forbidden", &"coin_tempest", 2),
		make_card("Taxing Gale", 1, [Card.Sin.GREED], [Fx.damage(5, 2, 0, TargetType.AreaType.CONE, 1), Fx.push(2, 2, TargetType.AreaType.CONE, 1)], "Shove the crowd into the pit.", "Common", &"taxing_gale", 2),
		# Sloth (3)
		make_card("Tectonic Ripple", 2, [Card.Sin.SLOTH], [Fx.push(2, 2, TargetType.AreaType.RING, 2), Fx.damage(7, 2, 0, TargetType.AreaType.RING, 2)], "Let the ground itself demand space.", "Rare", &"tectonic_ripple", 4),
		make_card("Mire of Apathy", 1, [Card.Sin.SLOTH], [Fx.vulnerable(2, 3, TargetType.AreaType.RADIUS, 2), Fx.shield(6)], "Slow their resolve, harden yours.", "Common", &"mire_of_apathy", 3),
		make_card("Gravity Well", 2, [Card.Sin.SLOTH], [Fx.pull(3, 3, TargetType.AreaType.RADIUS, 2), Fx.damage(8, 3, 0, TargetType.AreaType.RADIUS, 2, 0, 0, 5, 1, 0, false, 1, 0)], "Heavy enough to drag the whole room.", "Forbidden", &"gravity_well", 5),
		# Pride (2)
		make_card("Royal Shockwave", 2, [Card.Sin.PRIDE], [Fx.damage(12, 1, 0, TargetType.AreaType.RING, 1), Fx.push(2, 1, TargetType.AreaType.RING, 1)], "None may stand within arm's reach.", "Rare", &"royal_shockwave", 3),
		make_card("Decree of Exile", 2, [Card.Sin.PRIDE], [Fx.damage(10, 3, 0, TargetType.AreaType.RADIUS, 1), Fx.push(2, 3, TargetType.AreaType.RADIUS, 1), Fx.vulnerable(2, 3, TargetType.AreaType.RADIUS, 1)], "Scatter the rabble from your sight.", "Forbidden", &"decree_of_exile", 3),

		# --- 7 SAME-SIN DECK-SCALING CARDS (1 per Sin) ---
		make_card("Velvet Devotion", 1, [Card.Sin.LUST], [Fx.damage_deck_sin(4, 2, Card.Sin.LUST, 1, TargetType.AreaType.SINGLE, 0, 50)], "Every step of longing sharpens the kiss.", "Rare", &"velvet_devotion", 1, [Fx.move(2)], "Step (2)"),
		make_card("Endless Appetite", 1, [Card.Sin.GLUTTONY], [Fx.heal_deck_sin(4, Card.Sin.GLUTTONY, 2), Fx.damage(6, 1)], "The more you hoard for the table, the deeper the feast heals.", "Rare", &"endless_appetite", 2),
		make_card("Crimson Crescendo", 1, [Card.Sin.WRATH], [Fx.damage_deck_sin(6, 1, Card.Sin.WRATH, 1), Fx.burn(2, 1)], "Every spark in your arsenal feeds the blaze.", "Rare", &"crimson_crescendo", 2),
		make_card("Covetous Edge", 1, [Card.Sin.ENVY], [Fx.damage_deck_sin(5, 3, Card.Sin.ENVY, 1), Fx.vulnerable(2, 3)], "Each envious glance carves deeper.", "Rare", &"covetous_edge", 1),
		make_card("Compound Interest", 1, [Card.Sin.GREED], [Fx.shield_deck_sin(5, Card.Sin.GREED, 2), Fx.damage(5, 2)], "Every coin in the ledger compounds the wall.", "Rare", &"compound_interest", 1),
		make_card("Monolith Vow", 1, [Card.Sin.SLOTH], [Fx.shield_deck_sin(6, Card.Sin.SLOTH, 2), Fx.thorns(2)], "Stone remembers every hour you refused to move.", "Rare", &"monolith_vow", 4),
		make_purist_pride_card("Sovereign Legion", 2, [Fx.damage_deck_sin(10, 2, Card.Sin.PRIDE, 2), Fx.strength(1)], "A lone crown backed by an empire of vows.", "Rare", &"sovereign_legion", 2),

		# --- 6 CROSS-SIN PAIRING DECK-SCALING CARDS ---
		make_card("Gilded Temptation", 1, [Card.Sin.LUST], [Fx.damage_deck_sin(5, 2, Card.Sin.GREED, 2)], "A velvet purse opens every door.", "Rare", &"gilded_temptation", 0, [Fx.move(2)], "Step (2)"),
		make_card("Bloodfire Feast", 2, [Card.Sin.WRATH], [Fx.damage_deck_sin(8, 1, Card.Sin.GLUTTONY, 2, TargetType.AreaType.SINGLE, 0, 50)], "The hotter the forge, the hungrier the blade.", "Rare", &"bloodfire_feast", 2),
		make_card("Crownbreaker", 1, [Card.Sin.ENVY], [Fx.damage_deck_sin(6, 3, Card.Sin.PRIDE, 2), Fx.vulnerable(2, 3)], "Every jewel on their brow is one you counted first.", "Rare", &"crownbreaker", 1),
		make_card("Vault of Ages", 1, [Card.Sin.GREED], [Fx.shield_deck_sin(6, Card.Sin.SLOTH, 2), Fx.draw(1)], "Patience turns copper into granite.", "Rare", &"vault_of_ages", 3),
		make_card("Hibernating Maw", 1, [Card.Sin.SLOTH], [Fx.shield_deck_sin(7, Card.Sin.GLUTTONY, 2), Fx.heal(4)], "Sleep full, wake unbreakable.", "Rare", &"hibernating_maw", 3),
		make_card("Imperious Fury", 2, [Card.Sin.PRIDE], [Fx.damage_deck_sin(9, 2, Card.Sin.WRATH, 2, TargetType.AreaType.LINE, 3), Fx.push(1, 2, TargetType.AreaType.LINE, 3)], "A king's anger leaves no horizon.", "Rare", &"imperious_fury", 2),

		# --- 5 WRATH LOW-HP CARDS ---
		make_card("Scarred Fury", 1, [Card.Sin.WRATH], [Fx.damage(7, 1), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HP_BELOW_PERCENT, [Fx.damage(6, 1), Fx.burn(2, 1)], Card.Sin.WRATH, 50)], "Every wound remembers how to swing back.", "Common", &"scarred_fury", 1),
		make_card("Last Ember", 1, [Card.Sin.WRATH], [Fx.damage_missing_hp(6, 1, 50), Fx.burn(2, 1)], "Cornered flame burns hottest.", "Rare", &"last_ember", 0),
		make_card("Bloodletting Roar", 1, [Card.Sin.WRATH], [Fx.self_damage(4), Fx.strength(2), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HP_BELOW_PERCENT, [Fx.energy(1), Fx.draw(1)], Card.Sin.WRATH, 50)], "Cut deeper—let the fear bleed out.", "Common", &"bloodletting_roar", 2),
		make_card("Deathwish Charge", 1, [Card.Sin.WRATH], [Fx.damage(8, 2, 0, TargetType.AreaType.LINE, 3), Fx.if_cond(ConditionalEffect.Condition.PLAYER_HP_BELOW_PERCENT, [Fx.lifesteal_damage(6, 2, 50, TargetType.AreaType.LINE, 3)], Card.Sin.WRATH, 35)], "Nothing left to guard, everything to burn.", "Rare", &"deathwish_charge", 1, [Fx.move(2)], "Step (2)"),
		make_card("Martyr's Pyre", 2, [Card.Sin.WRATH], [Fx.damage_missing_hp(10, 2, 60, TargetType.AreaType.RADIUS, 1), Fx.shield_missing_hp(6, 40), Fx.burn(3, 2, TargetType.AreaType.RADIUS, 1)], "Turn your own ashes into a wall of fire.", "Forbidden", &"martyrs_pyre", 2),
	]

static func load_custom_cards() -> Array[Card]:
	var result: Array[Card] = []
	if not DirAccess.dir_exists_absolute(CARDS_DATA_DIR):
		return result
	var dir := DirAccess.open(CARDS_DATA_DIR)
	if dir == null:
		return result
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".tres"):
			var path := CARDS_DATA_DIR.path_join(fname)
			var res := load(path)
			if res is Card:
				var c := res as Card
				if c.id == &"":
					c.id = c.get_effective_id()
				result.append(c)
		fname = dir.get_next()
	dir.list_dir_end()
	return result

static func get_all_cards() -> Array[Card]:
	var by_id: Dictionary = {}
	var order: Array[StringName] = []

	var builtins: Array[Card] = [create_walk(), create_strike(), create_bolt(), create_ward(), create_burden(), create_obsession()]
	builtins.append_array(create_all_draftable_cards())
	for c in builtins:
		var cid := c.get_effective_id()
		if not by_id.has(cid):
			order.append(cid)
		by_id[cid] = c

	for c in load_custom_cards():
		var cid := c.get_effective_id()
		if not by_id.has(cid):
			order.append(cid)
		by_id[cid] = c

	for c in _get_mod_cards():
		var cid: StringName = c.get_effective_id()
		if not by_id.has(cid):
			order.append(cid)
		by_id[cid] = c

	var result: Array[Card] = []
	for cid in order:
		result.append(by_id[cid])
	return result

static func _get_mod_cards() -> Array:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		var mm := (ml as SceneTree).root.get_node_or_null("ModManager")
		if mm != null:
			var arr: Variant = mm.get("loaded_cards")
			if arr is Array:
				return arr
	return []

static func get_all_card_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for c in get_all_cards():
		ids.append(c.get_effective_id())
	return ids

static func _make_event_card(card_name: String, cost: int, sins: Array[int], effects: Array[Effect], flavor: String, id: StringName, weight: int, exhaust_card: bool = false) -> Card:
	var c := make_card(card_name, cost, sins, effects, flavor, "Forbidden", id, weight)
	c.tags = ["Event"]
	c.exhaust = exhaust_card
	return c

static func get_event_cards() -> Array[Card]:
	return [
		_make_event_card("Ash-Baked Loaf", 0, [Card.Sin.GLUTTONY], [Fx.heal(10), Fx.temp_hp(8), Fx.draw(1)], "Warm from the marrow. Never grows stale.", &"ev_ash_loaf", 0, true),
		_make_event_card("Weeping Masque", 1, [Card.Sin.LUST], [Fx.elusive(1), Fx.move(3), Fx.vulnerable(2, 3)], "Wear another's sorrow and vanish between blinks.", &"ev_weeping_masque", 0),
		_make_event_card("Ferryman's Oar", 1, [Card.Sin.GREED, Card.Sin.SLOTH], [Fx.damage(10, 2), Fx.push(3, 2)], "Shove them off the stone; collect what sinks.", &"ev_ferryman_oar", 2),
		_make_event_card("Tempered Slag", 1, [Card.Sin.WRATH], [Fx.damage(10, 2), Fx.burn(3, 2), Fx.strength(1, Effect.Duration.THIS_TURN)], "Forged without a hammer—only stubborn fury.", &"ev_tempered_slag", 1),
		_make_event_card("Echo of Murder", 0, [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.next_card_mod(false, 2), Fx.strength(2, Effect.Duration.THIS_TURN)], "A single remembered swing, sharper than steel.", &"ev_echo_murder", 0, true),
		_make_event_card("Cracked Shard", 0, [Card.Sin.ENVY], [Fx.steal_card(1, 4), Fx.vulnerable(2, 4)], "Cut cleanly by a blind glassmaker.", &"ev_cracked_shard", 0),
		_make_event_card("Sovereign's Ribbon", 1, [Card.Sin.LUST, Card.Sin.PRIDE], [Fx.move(3), Fx.draw(2), Fx.shield(6)], "A line torn from the First Choir's hymn.", &"ev_sovereign_ribbon", 0),
		_make_event_card("Champion's Encore", 2, [Card.Sin.WRATH], [Fx.next_card_mod(true, 0), Fx.strength(2)], "The roaring pit demands one more blow.", &"ev_champions_encore", 2, true),
		# --- 3-STAGE KEEPSAKE CHAIN CARDS ---
		_make_event_card("Rusted Key", 1, [], [], "Opens nothing down here. Yet it hums near sealed doors.", &"ev_rusted_key", 2, true),
		_make_event_card("Brass Skeleton Key", 0, [Card.Sin.GREED, Card.Sin.ENVY], [Fx.draw(1), Fx.move(2)], "The teeth shifted when you touched the first lock.", &"ev_brass_key", 0),
		_make_event_card("Vaultbreaker's Key", 0, [Card.Sin.GREED, Card.Sin.PRIDE], [Fx.energy(2), Fx.draw(2), Fx.next_card_mod(true, 0)], "Every seal remembers the hand that broke it.", &"ev_vaultbreaker_key", 0, true),
		_make_event_card("Piece of Cake", 1, [Card.Sin.GLUTTONY], [Fx.heal(1)], "Hard as brick. Surely someone appreciates it.", &"ev_stale_crumb", 2, true),
		_make_event_card("Frosted Slice", 0, [Card.Sin.GLUTTONY], [Fx.heal(6), Fx.temp_hp(6)], "Glazed in pale ash-sugar. Still waiting for a table.", &"ev_frosted_slice", 1),
		_make_event_card("Banquet of the Seventh", 0, [Card.Sin.GLUTTONY, Card.Sin.PRIDE], [Fx.heal(18), Fx.temp_hp(16), Fx.strength(2), Fx.draw(2)], "Served only once in an age.", &"ev_banquet_seventh", 0, true),
		_make_event_card("Unlit Candle", 1, [Card.Sin.WRATH], [Fx.burn(1, 1)], "Won't catch. Carries the scent of an older altar.", &"ev_unlit_candle", 2),
		_make_event_card("Smoldering Wick", 1, [Card.Sin.WRATH], [Fx.burn(3, 2), Fx.move(2)], "Hisses softly whenever you step closer to the top.", &"ev_smoldering_wick", 1),
		_make_event_card("Firstborn Flame", 1, [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.damage(14, 2, 0, TargetType.AreaType.RADIUS, 2), Fx.burn(5, 2, TargetType.AreaType.RADIUS, 2), Fx.strength(2)], "Before the Seven fell, this burned white.", &"ev_firstborn_flame", 0, true),
	]

static var _card_id_cache: Dictionary = {}
static var _card_cache_mod_count: int = -1

static func invalidate_card_cache() -> void:
	_card_id_cache.clear()
	_card_cache_mod_count = -1

static func get_card_by_id(card_id: StringName) -> Card:
	if card_id == &"":
		return null
	if card_id == &"fleet_step":
		var fs := make_card("Fleet Step", 0, [Card.Sin.LUST], [Fx.move(1)], "Born of momentum.", "Common", &"fleet_step", 0)
		fs.exhaust = true
		return fs
	var mod_count := _get_mod_cards().size()
	if _card_id_cache.is_empty() or _card_cache_mod_count != mod_count:
		_card_id_cache.clear()
		_card_cache_mod_count = mod_count
		for c in get_all_cards():
			if c != null:
				_card_id_cache[c.get_effective_id()] = c
		for ec in get_event_cards():
			if ec != null:
				_card_id_cache[ec.get_effective_id()] = ec
	var cached: Card = _card_id_cache.get(card_id, null)
	if cached != null:
		return cached.duplicate(true) as Card
	# Also resolve stolen enemy cards without exposing them to drafts/shops
	return EnemyEncounters.find_enemy_card_by_id(card_id)

static func create_enemy_deck(archetype: String = "balanced") -> Array[Card]:
	var pool := create_all_draftable_cards()
	match archetype:
		"swift":
			return [create_walk(), create_walk(), pool[0], pool[1], pool[9], pool[12], create_strike()] # avg wt ~1.0
		"heavy":
			return [pool[3], pool[4], pool[6], pool[7], pool[13], pool[14], create_ward()] # avg wt ~3.3
		"boss":
			return [pool[15], pool[16], pool[8], pool[7], pool[14], pool[13], create_walk()] # avg wt ~2.6
		_:
			return [create_walk(), create_strike(), create_ward(), pool[9], pool[6], pool[3]] # avg wt ~2.0

static func create_starter_deck(archetype: String = "Fallen Sovereign") -> Array[Card]:
	if archetype == "Apostate":
		return [
			create_strike(), create_strike(), create_strike(), create_strike(),
			create_walk(), create_walk(),
			get_card_by_id(&"velvet_step"),
			create_burden(),
		]
	match archetype:
		"Velvet Dancer": # Lust: agile skirmisher (Elusive + move chains)
			return [
				create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"velvet_step"),
				get_card_by_id(&"silk_feint"),
				get_card_by_id(&"skirmish_waltz"),
			]
		"Hollow Maw": # Gluttony: sustain / Temp HP bruiser
			return [
				create_strike(), create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"flesh_cushion"),
				get_card_by_id(&"bitter_feast"),
				get_card_by_id(&"gorge_on_cinders"),
			]
		"Cinder Zealot", "Heretic": # Wrath: burn & aggressive multi-hit
			return [
				create_strike(), create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"flurry_of_ash"),
				get_card_by_id(&"cauterize"),
				get_card_by_id(&"reckless_cleave"),
			]
		"Mirror Thief", "Turncoat": # Envy: ranged sniper & Vulnerable control
			return [
				create_bolt(), create_bolt(), create_bolt(),
				create_walk(), create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"green_gaze"),
				get_card_by_id(&"expose_weakness"),
				get_card_by_id(&"borrowed_allure"),
			]
		"Gilded Broker": # Greed: economy & Souls-scaling
			return [
				create_strike(), create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"midas_toll"),
				get_card_by_id(&"gilded_knuckles"),
				get_card_by_id(&"sleight_of_coin"),
			]
		"Iron Sleeper": # Sloth: heavy Shield & Thorns fortress
			return [
				create_strike(), create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"briar_mantle"),
				get_card_by_id(&"iron_apathy"),
				get_card_by_id(&"heavy_hand"),
			]
		_: # Fallen Sovereign (Pride) & legacy fallback
			return [
				create_strike(), create_strike(), create_strike(), create_strike(),
				create_walk(), create_walk(), create_walk(),
				get_card_by_id(&"crowns_decree"),
				get_card_by_id(&"crown_of_nails"),
				get_card_by_id(&"immaculate_blade"),
			]

static func _make_mp_card(card_name: String, cost: int, sins: Array[int], effects: Array[Effect], flavor: String, rarity: String, id: StringName, weight: int) -> Card:
	var c := make_card(card_name, cost, sins, effects, flavor, rarity, id, weight)
	c.tags = ["Multiplayer"]
	return c

static func get_draft_rarity_odds(act_number: int) -> Dictionary:
	var a := clampi(act_number, 1, 7)
	match a:
		1: return {"Common": 0.75, "Rare": 0.22, "Forbidden": 0.03}
		2: return {"Common": 0.60, "Rare": 0.33, "Forbidden": 0.07}
		3: return {"Common": 0.45, "Rare": 0.42, "Forbidden": 0.13}
		4: return {"Common": 0.32, "Rare": 0.48, "Forbidden": 0.20}
		5: return {"Common": 0.22, "Rare": 0.50, "Forbidden": 0.28}
		_: return {"Common": 0.14, "Rare": 0.50, "Forbidden": 0.36}

static func _roll_rarity(odds: Dictionary) -> String:
	var r := randf()
	var c_cut: float = odds["Common"]
	var r_cut: float = c_cut + odds["Rare"]
	if r < c_cut:
		return "Common"
	elif r < r_cut:
		return "Rare"
	return "Forbidden"

static func _pick_from_pool_by_rarity(pool: Array[Card], target_rarity: String, exclude_ids: Dictionary, required_sin: int = -1) -> Card:
	var candidates: Array[Card] = []
	for c in pool:
		var cid := c.get_effective_id()
		if exclude_ids.has(cid):
			continue
		if required_sin >= 0 and not (required_sin in c.sins):
			continue
		if c.rarity == target_rarity:
			candidates.append(c)
	if candidates.is_empty():
		for c in pool:
			var cid := c.get_effective_id()
			if exclude_ids.has(cid):
				continue
			if required_sin >= 0 and not (required_sin in c.sins):
				continue
			candidates.append(c)
	if candidates.is_empty():
		return null
	candidates.shuffle()
	return candidates[0].duplicate(true) as Card

static func pick_draft_choices(count: int = 3, preferred_sin: int = -1, act_number: int = 1, rare_or_better_only: bool = false, allowed_sins: Array[int] = []) -> Array[Card]:
	var pool: Array[Card] = create_all_draftable_cards()
	var custom_ids: Dictionary = {}
	for c in load_custom_cards():
		custom_ids[c.get_effective_id()] = c
	for c in _get_mod_cards():
		custom_ids[c.get_effective_id()] = c
	var merged: Array[Card] = []
	for c in pool:
		var cid := c.get_effective_id()
		if custom_ids.has(cid):
			merged.append(custom_ids[cid])
			custom_ids.erase(cid)
		else:
			merged.append(c)
	for cid in custom_ids.keys():
		merged.append(custom_ids[cid])
	if not NetworkManager.is_multiplayer:
		var sp_only: Array[Card] = []
		for c in merged:
			if c != null and not ("Multiplayer" in c.tags):
				sp_only.append(c)
		merged = sp_only
	if not allowed_sins.is_empty():
		var filtered: Array[Card] = []
		for c in merged:
			if c == null:
				continue
			if c.sins.is_empty():
				filtered.append(c)
				continue
			var ok := false
			for s in c.sins:
				if s in allowed_sins:
					ok = true
					break
			if ok:
				filtered.append(c)
		if filtered.size() >= count:
			merged = filtered

	var odds := {"Common": 0.0, "Rare": 0.72, "Forbidden": 0.28} if rare_or_better_only else get_draft_rarity_odds(act_number)
	var choices: Array[Card] = []
	var used_ids: Dictionary = {}

	if preferred_sin >= 0 and choices.size() < count:
		var rar := _roll_rarity(odds)
		var first := _pick_from_pool_by_rarity(merged, rar, used_ids, preferred_sin)
		if first != null:
			choices.append(first)
			used_ids[first.get_effective_id()] = true

	while choices.size() < count:
		var rar := _roll_rarity(odds)
		var next_card := _pick_from_pool_by_rarity(merged, rar, used_ids, -1)
		if next_card == null:
			break
		choices.append(next_card)
		used_ids[next_card.get_effective_id()] = true

	return choices
