@tool
extends RefCounted

class_name EnemyEncounters

static func _make_enemy_card(
	card_name: String,
	sins: Array[int],
	effects: Array[Effect],
	weight: int,
	id_str: String,
	is_signature: bool = false
) -> Card:
	var c := CardLibrary.make_card(card_name, 1, sins, effects, "", "Rare" if is_signature else "Common", StringName(id_str), weight)
	if is_signature:
		c.tags = ["Signature"]
	return c

static var _enemy_card_cache: Dictionary = {}

const ENEMY_FLAVOR_TEXTS: Dictionary = {
	"Whisper Imp": "Born from half-remembered regrets, it chatters at the edge of earshot until nerves fray.",
	"Cinder Wisp": "A stray spark that refused to die with the last hearth, drifting toward anything still warm.",
	"Ash Husk": "Hollowed out by centuries of ashfall, it shambles forward only because stopping means crumbling.",
	"Succubus": "She wears the face of whatever you left behind and waits for you to step within arm's reach.",
	"Gluttonous Blob": "A swollen tide of tallow and cinder that swallows steel, bone, and embers alike.",
	"Ember Brute": "Forged in the furnace pits, its fists still glow white-hot from the chains that once bound it.",
	"Ash Hellhound": "Tracked by the scent of cooling blood, it hunts in lunges that leave scorched pawprints behind.",
	"Plague Doctor": "Behind its brass beak, every remedy is measured in rot, fever, and slow decay.",
	"Mirror Wraith": "It only exists in the corner of your eye—and strikes hardest the moment you look away.",
	"Drowsy Shade": "Where its shadow settles, eyelids grow heavy and every step feels knee-deep in mud.",
	"Gilded Mimic": "It learned long ago that greed opens more doors than teeth ever could.",
	"Choir Acolyte": "Its cracked censer still swings to a hymn no living throat remembers.",
	"Censer Bearer": "Bound to an iron thurible, it summons lesser shades from the smoke of burnt offerings.",
	"Phantom Siren": "Her voice carries cleanly across broken stone, luring wanderers toward the drop.",
	"Soul Leech": "Blind and pale, it drinks the heat straight out of a beating pulse.",
	"Ash Centipede": "Dozen-legged and armored in fused slag, it skitters through coals without slowing.",
	"Stone Gargoyle": "Carved to guard cathedrals that sank into the pit; it still keeps watch over the rubble.",
	"Ember Spider": "It spins silk of glowing filament, pinning prey to the floor before the fire catches.",
	"Scythe Reaper": "An unhurried harvester that measures a life by the length of a single shadow.",
	"Headless Executioner": "Still gripping its great-axe, it swings by memory for the neck it can no longer see.",
	"Shackled Prisoner": "Half-broken chains trail from its wrists—each snap of iron makes its next blow fiercer.",
	"Inquisitor Knight": "Sworn to purge heresy with brand and blade, long after the order itself turned to ash.",
	"Gilded Golem": "Melt enough stolen coin together and even metal begins to covet what you carry.",
	"Crimson Duelist": "A duelist who traded every oath for speed, dancing through blades without a scratch.",
}

static func get_flavor_for_name(enemy_name: String) -> String:
	return str(ENEMY_FLAVOR_TEXTS.get(enemy_name, ""))

static func find_enemy_card_by_id(card_id: StringName) -> Card:
	if card_id == &"":
		return null
	if _enemy_card_cache.is_empty():
		var configs: Array[Dictionary] = [
			create_chaff_imp(Vector2i.ZERO),
			create_chaff_wisp(Vector2i.ZERO),
			create_chaff_husk(Vector2i.ZERO),
			create_standard_succubus(Vector2i.ZERO),
			create_standard_glutton(Vector2i.ZERO),
			create_standard_brute(Vector2i.ZERO),
			create_standard_hellhound(Vector2i.ZERO),
			create_standard_plague_doctor(Vector2i.ZERO),
			create_standard_wraith(Vector2i.ZERO),
			create_standard_drowsy(Vector2i.ZERO),
			create_standard_soul_mimic(Vector2i.ZERO),
			create_support_acolyte(Vector2i.ZERO),
			create_summoner_censer(Vector2i.ZERO),
			create_standard_siren(Vector2i.ZERO),
			create_standard_leech(Vector2i.ZERO),
			create_standard_centipede(Vector2i.ZERO),
			create_standard_gargoyle(Vector2i.ZERO),
			create_standard_spider(Vector2i.ZERO),
			create_standard_reaper(Vector2i.ZERO),
			create_elite_executioner(Vector2i.ZERO),
			create_elite_inquisitor(Vector2i.ZERO),
			create_standard_prisoner(Vector2i.ZERO),
			create_elite_golem(Vector2i.ZERO),
			create_elite_duelist(Vector2i.ZERO),
		]
		for sin_val in [Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH, Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE]:
			for bcfg in get_bosses_for_sin(sin_val, Vector2i.ZERO, 1.0):
				configs.append(bcfg)
		for cfg in configs:
			for c in cfg.get("deck_cards", []):
				if c is Card:
					_enemy_card_cache[c.get_effective_id()] = c
	var found: Card = _enemy_card_cache.get(card_id, null)
	return found.duplicate(true) as Card if found != null else null

static func create_chaff_imp(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Whisper Imp",
		"tier": Unit.EnemyTier.CHAFF,
		"ai_pathing": Unit.AIPathing.MAD,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(18 * hp_scale),
		"atk": roundi(6 * hp_scale),
		"range": 1,
		"base_weight": 6,
		"sin": Card.Sin.LUST,
		"color": Color(0.75, 0.25, 0.50),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Quick Scratch", [Card.Sin.LUST], [Fx.move(2), Fx.damage(6, 1)], 6, "e_quick_scratch"),
			_make_enemy_card("Imp Nip", [Card.Sin.LUST], [Fx.damage(7, 1)], 7, "e_imp_nip"),
		],
	}

static func create_chaff_wisp(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Cinder Wisp",
		"tier": Unit.EnemyTier.CHAFF,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(16 * hp_scale),
		"atk": roundi(7 * hp_scale),
		"range": 4,
		"base_weight": 6,
		"ai_targeting": Unit.AITargeting.STALKER,
		"sin": Card.Sin.WRATH,
		"color": Color(0.96, 0.48, 0.16),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Ember Dart", [Card.Sin.WRATH], [Fx.damage(7, 4)], 6, "e_ember_dart"),
			_make_enemy_card("Spark Drift", [Card.Sin.WRATH], [Fx.move(2), Fx.burn(2, 4)], 7, "e_spark_drift"),
		],
	}

static func create_chaff_husk(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Ash Husk",
		"tier": Unit.EnemyTier.CHAFF,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(24 * hp_scale),
		"atk": roundi(6 * hp_scale),
		"range": 1,
		"base_weight": 8,
		"sin": Card.Sin.SLOTH,
		"color": Color(0.42, 0.48, 0.72),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Slow Shamble", [Card.Sin.SLOTH], [Fx.move(1), Fx.damage(6, 1), Fx.shield(4)], 10, "e_slow_shamble"),
		],
	}

static func create_standard_succubus(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Succubus",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 2,
		"fixed_order": false,
		"hp": roundi(30 * hp_scale),
		"atk": roundi(9 * hp_scale),
		"range": 3,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.BREAKER,
		"sin": Card.Sin.LUST,
		"color": Color(0.88, 0.25, 0.60),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Whisper Lash", [Card.Sin.LUST], [Fx.damage(9, 3)], 4, "e_whisper_lash"),
			_make_enemy_card("Velvet Glide", [Card.Sin.LUST], [Fx.move(3), Fx.shield(6)], 4, "e_velvet_glide"),
			_make_enemy_card("Siren's Kiss", [Card.Sin.LUST, Card.Sin.WRATH], [Fx.damage(10, 3), Fx.burn(2, 3)], 6, "e_sirens_kiss"),
		],
	}

static func create_standard_glutton(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Fixed cycle: Feast -> Feast -> Belly Burst (Explode, swells +1 Radius per 2 Strength)!
	var burst_dmg := Fx.damage(22, 2, 0, TargetType.AreaType.RADIUS, 1)
	burst_dmg.bonus_area_size_per_strength = 2
	return {
		"name": "Gluttonous Blob",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.MAD,
		"hand_size": 2,
		"fixed_order": true,
		"hp": roundi(40 * hp_scale),
		"atk": roundi(10 * hp_scale),
		"range": 1,
		"base_weight": 7,
		"sin": Card.Sin.GLUTTONY,
		"color": Color(0.55, 0.78, 0.20),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Feast", [Card.Sin.GLUTTONY], [Fx.heal(8), Fx.strength(2)], 5, "e_feast_1"),
			_make_enemy_card("Feast", [Card.Sin.GLUTTONY], [Fx.heal(8), Fx.strength(2)], 5, "e_feast_2"),
			_make_enemy_card("Belly Burst", [Card.Sin.GLUTTONY, Card.Sin.WRATH], [burst_dmg], 8, "e_belly_burst", true),
		],
	}

static func create_standard_brute(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Ember Brute",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.MAD,
		"hand_size": 2,
		"fixed_order": false,
		"hp": roundi(38 * hp_scale),
		"atk": roundi(11 * hp_scale),
		"range": 1,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.RIVAL,
		"sin": Card.Sin.WRATH,
		"color": Color(0.90, 0.22, 0.18),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Cinder Charge", [Card.Sin.WRATH], [Fx.move(2), Fx.damage(11, 1)], 5, "e_cinder_charge"),
			_make_enemy_card("Hellfire Cleave", [Card.Sin.WRATH], [Fx.damage(9, 1), Fx.push(1, 1)], 6, "e_brute_cleave"),
			_make_enemy_card("Brand Strike", [Card.Sin.WRATH], [Fx.damage(6, 1), Fx.burn(2, 1)], 5, "e_brand_strike"),
			_make_enemy_card("Meteor Stomp", [Card.Sin.WRATH], [Fx.damage(11, 1, 0, TargetType.AreaType.RADIUS, 1), Fx.push(1, 1)], 8, "e_meteor_stomp", true),
		],
	}

static func create_standard_hellhound(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Fast pack hunter: dashes onto wounded heroes and exposes them with Vulnerable.
	return {
		"name": "Ash Hellhound",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.MAD,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(22 * hp_scale),
		"atk": roundi(8 * hp_scale),
		"range": 1,
		"base_weight": 5,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.WRATH,
		"color": Color(0.92, 0.34, 0.20),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Pounce", [Card.Sin.WRATH], [Fx.move(3), Fx.damage(7, 1)], 4, "e_hound_pounce"),
			_make_enemy_card("Rending Bite", [Card.Sin.WRATH], [Fx.move(2), Fx.damage(6, 1), Fx.vulnerable(2, 1)], 5, "e_hound_bite"),
		],
	}

static func create_standard_plague_doctor(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Debuff spreader: applies Burn & Vulnerable from Range 3 to prime allies' big bursts.
	return {
		"name": "Plague Doctor",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(24 * hp_scale),
		"atk": roundi(5 * hp_scale),
		"range": 3,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.ZEALOT,
		"sin": Card.Sin.GLUTTONY,
		"color": Color(0.56, 0.76, 0.28),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Blight Vial", [Card.Sin.GLUTTONY], [Fx.vulnerable(2, 3), Fx.damage(5, 3)], 5, "e_pd_vial"),
			_make_enemy_card("Fever Mist", [Card.Sin.WRATH, Card.Sin.GLUTTONY], [Fx.burn(3, 3, TargetType.AreaType.RADIUS, 1)], 5, "e_pd_mist"),
			_make_enemy_card("Miasma Flask", [Card.Sin.GLUTTONY], [Fx.vulnerable(1, 3, TargetType.AreaType.RADIUS, 1), Fx.burn(2, 3, TargetType.AreaType.RADIUS, 1)], 6, "e_pd_tonic", true),
		],
	}

static func create_standard_wraith(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Mirror Wraith",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 2,
		"fixed_order": false,
		"hp": roundi(24 * hp_scale),
		"atk": roundi(7 * hp_scale),
		"range": 4,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.ENVY,
		"color": Color(0.18, 0.72, 0.56),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Green Gaze", [Card.Sin.ENVY], [Fx.damage(7, 4), Fx.shield(4)], 5, "e_green_gaze"),
			_make_enemy_card("Shade Shift", [Card.Sin.ENVY], [Fx.move(2), Fx.elusive(1)], 4, "e_shade_shift"),
		],
	}

static func create_standard_drowsy(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Fixed cycle: Guard -> Rest -> Heavy Sigh
	return {
		"name": "Drowsy Shade",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 2,
		"fixed_order": true,
		"hp": roundi(26 * hp_scale),
		"atk": roundi(6 * hp_scale),
		"range": 3,
		"base_weight": 7,
		"sin": Card.Sin.SLOTH,
		"color": Color(0.38, 0.48, 0.78),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Iron Apathy", [Card.Sin.SLOTH], [Fx.shield(10)], 6, "e_drowsy_guard"),
			_make_enemy_card("Restful Pause", [Card.Sin.SLOTH], [Fx.heal(6), Fx.shield(5)], 6, "e_drowsy_rest"),
			_make_enemy_card("Heavy Sigh", [Card.Sin.SLOTH], [Fx.damage(9, 3), Fx.increase_weight(1, Effect.Duration.THIS_COMBAT, true)], 7, "e_heavy_sigh", true),
		],
	}

static func create_standard_soul_mimic(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Fixed cycle: steals Souls for 3 turns, then flees on turn 4! Slay it before it escapes to recover them.
	return {
		"name": "Gilded Mimic",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(30 * hp_scale),
		"atk": 0,
		"range": 1,
		"base_weight": 6,
		"sin": Card.Sin.GREED,
		"color": Color(0.96, 0.78, 0.24),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Pickpocket", [Card.Sin.GREED], [Fx.move(2), Fx.steal_souls(8)], 4, "e_mimic_steal_1"),
			_make_enemy_card("Pilfer", [Card.Sin.GREED], [Fx.move(2), Fx.steal_souls(10)], 4, "e_mimic_steal_2"),
			_make_enemy_card("Hoard", [Card.Sin.GREED], [Fx.move(2), Fx.steal_souls(12)], 4, "e_mimic_steal_3"),
			_make_enemy_card("Flee!", [Card.Sin.GREED], [Fx.flee()], 5, "e_mimic_flee", true),
		],
	}

static func create_support_acolyte(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Support unit: bolsters allies with Shield/Strength/Heal while chipping from Range 3.
	return {
		"name": "Choir Acolyte",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(22 * hp_scale),
		"atk": roundi(5 * hp_scale),
		"range": 3,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.STALKER,
		"sin": Card.Sin.PRIDE,
		"color": Color(0.76, 0.56, 0.94),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Litany of Iron", [Card.Sin.PRIDE], [Fx.buff_allies(7, 0, 0)], 5, "e_aco_litany"),
			_make_enemy_card("Ash Bolt", [Card.Sin.PRIDE], [Fx.damage(6, 3)], 5, "e_aco_bolt"),
			_make_enemy_card("Hymn of Mending", [Card.Sin.GLUTTONY], [Fx.buff_allies(0, 7, 0)], 6, "e_aco_hymn"),
		],
	}

static func create_summoner_censer(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Special-objective summoner: calls minions until slain (killing it collapses all its summons!).
	return {
		"name": "Censer Bearer",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(32 * hp_scale),
		"atk": roundi(5 * hp_scale),
		"range": 3,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.STALKER,
		"sin": Card.Sin.SLOTH,
		"color": Color(0.88, 0.66, 0.30),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Toll the Bell", [Card.Sin.SLOTH], [Fx.summon_enemy("husk", 2)], 5, "e_cen_toll_1"),
			_make_enemy_card("Incense Chant", [Card.Sin.PRIDE], [Fx.buff_allies(6, 0, 1)], 5, "e_cen_chant"),
			_make_enemy_card("Rouse the Imp", [Card.Sin.LUST], [Fx.summon_enemy("imp", 2)], 5, "e_cen_toll_2", true),
		],
	}

static func create_standard_siren(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Phantom Siren",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(25 * hp_scale),
		"atk": roundi(7 * hp_scale),
		"range": 4,
		"base_weight": 6,
		"ai_targeting": Unit.AITargeting.STALKER,
		"sin": Card.Sin.LUST,
		"color": Color(0.68, 0.42, 0.92),
		"pos": pos,
		"add_obsession_every": 2,
		"deck_cards": [
			_make_enemy_card("Disorienting Waltz", [Card.Sin.LUST, Card.Sin.ENVY], [Fx.swap(4), Fx.vulnerable(1, 4)], 5, "e_siren_song"),
			_make_enemy_card("Haunting Aria", [Card.Sin.LUST], [Fx.damage(7, 4), Fx.burn(2, 4)], 6, "e_siren_dirge", true),
		],
	}

static func create_standard_leech(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Soul Leech",
		"tier": Unit.EnemyTier.STANDARD,
		"ai_pathing": Unit.AIPathing.CAREFUL,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(24 * hp_scale),
		"atk": roundi(7 * hp_scale),
		"range": 1,
		"base_weight": 6,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.GLUTTONY,
		"color": Color(0.68, 0.24, 0.44),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Siphon Bite", [Card.Sin.GLUTTONY], [Fx.move(2), Fx.damage(7, 1), Fx.heal(4)], 5, "e_leech_bite"),
			_make_enemy_card("Marrow Drain", [Card.Sin.GREED], [Fx.move(2), Fx.steal_souls(5), Fx.strength(1)], 5, "e_leech_drain", true),
		],
	}

static func create_standard_centipede(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Ash Centipede",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(28 * hp_scale),
		"atk": roundi(8 * hp_scale),
		"range": 1,
		"base_weight": 5,
		"ai_targeting": Unit.AITargeting.RIVAL,
		"sin": Card.Sin.WRATH,
		"color": Color(0.82, 0.36, 0.18),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Skitter Rush", [Card.Sin.WRATH], [Fx.move(3), Fx.damage(4, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 2), Fx.push(1, 1)], 4, "e_cent_rush"),
			_make_enemy_card("Chitin Sear", [Card.Sin.WRATH], [Fx.move(2), Fx.damage(3, 1, 0, TargetType.AreaType.SINGLE, 0, 0, 0, 5, 2), Fx.burn(2, 1)], 5, "e_cent_sear"),
		],
	}

static func create_standard_gargoyle(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Stone Gargoyle",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(34 * hp_scale),
		"atk": roundi(10 * hp_scale),
		"range": 1,
		"base_weight": 8,
		"ai_targeting": Unit.AITargeting.BREAKER,
		"sin": Card.Sin.SLOTH,
		"color": Color(0.56, 0.58, 0.68),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Stone Perch", [Card.Sin.SLOTH], [Fx.shield(10), Fx.thorns(3)], 6, "e_garg_perch_1"),
			_make_enemy_card("Granite Watch", [Card.Sin.SLOTH], [Fx.move(2), Fx.shield(8)], 6, "e_garg_watch"),
			_make_enemy_card("Crag Slam", [Card.Sin.WRATH], [Fx.move(2), Fx.damage(14, 1), Fx.push(2, 1)], 8, "e_garg_slam", true),
		],
	}

static func create_standard_spider(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Ember Spider",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(22 * hp_scale),
		"atk": roundi(6 * hp_scale),
		"range": 3,
		"base_weight": 6,
		"ai_targeting": Unit.AITargeting.STALKER,
		"sin": Card.Sin.ENVY,
		"color": Color(0.46, 0.72, 0.34),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Silk Snare", [Card.Sin.SLOTH], [Fx.pull(2, 3), Fx.increase_weight(1, Effect.Duration.THIS_COMBAT, true)], 5, "e_spid_snare"),
			_make_enemy_card("Venom Fang", [Card.Sin.ENVY], [Fx.damage(6, 3), Fx.burn(2, 3), Fx.vulnerable(1, 3)], 5, "e_spid_fang"),
		],
	}

static func create_standard_reaper(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Scythe Reaper",
		"tier": Unit.EnemyTier.STANDARD,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(30 * hp_scale),
		"atk": roundi(10 * hp_scale),
		"range": 2,
		"base_weight": 6,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.PRIDE,
		"color": Color(0.62, 0.32, 0.74),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Scythe Arc", [Card.Sin.WRATH], [Fx.move(1), Fx.damage(10, 2, 0, TargetType.AreaType.RADIUS, 1), Fx.burn(1, 2)], 6, "e_reap_arc", true),
			_make_enemy_card("Grave Step", [Card.Sin.SLOTH], [Fx.move(3), Fx.shield(6)], 4, "e_reap_step"),
		],
	}

static func create_elite_executioner(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Headless Executioner",
		"tier": Unit.EnemyTier.ELITE,
		"ai_pathing": Unit.AIPathing.MAD,
		"hand_size": 1,
		"fixed_order": true,
		"hp": roundi(44 * hp_scale),
		"atk": roundi(14 * hp_scale),
		"range": 1,
		"base_weight": 8,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.WRATH,
		"color": Color(0.84, 0.20, 0.22),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Hone the Edge", [Card.Sin.WRATH], [Fx.move(2), Fx.strength(2), Fx.shield(8)], 5, "e_exec_hone"),
			_make_enemy_card("Guillotine", [Card.Sin.WRATH], [Fx.move(1), Fx.damage(20, 1), Fx.vulnerable(2, 1)], 9, "e_exec_guil", true),
		],
	}

static func create_standard_prisoner(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Breaks 3 heavy exhaust shackles; once 0 remain in hand/deck, Desperate Lunge becomes Move 4 / 10 DMG / Retreat 4!
	var shackle_1 := _make_enemy_card("Destroy Shackles", [Card.Sin.PRIDE], [Fx.shackle_break()], 9, "e_shackle_break")
	shackle_1.exhaust = true
	shackle_1.tags = ["shackle"]
	var shackle_2 := _make_enemy_card("Destroy Shackles", [Card.Sin.PRIDE], [Fx.shackle_break()], 9, "e_shackle_break")
	shackle_2.exhaust = true
	shackle_2.tags = ["shackle"]
	var shackle_3 := _make_enemy_card("Destroy Shackles", [Card.Sin.PRIDE], [Fx.shackle_break()], 9, "e_shackle_break")
	shackle_3.exhaust = true
	shackle_3.tags = ["shackle"]
	return {
		"name": "Shackled Prisoner",
		"tier": Unit.EnemyTier.ELITE,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(48 * hp_scale),
		"atk": roundi(10 * hp_scale),
		"range": 1,
		"base_weight": 5,
		"ai_targeting": Unit.AITargeting.HUNTER,
		"sin": Card.Sin.WRATH,
		"color": Color(0.92, 0.34, 0.24),
		"pos": pos,
		"deck_cards": [
			shackle_1,
			shackle_2,
			shackle_3,
			_make_enemy_card("Unshackled Lunge", [Card.Sin.WRATH], [Fx.move(1), Fx.unshackled_strike(4, 10, 4, 4)], 5, "e_prisoner_lunge", true),
		],
	}

static func create_elite_inquisitor(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Inquisitor Knight",
		"tier": Unit.EnemyTier.ELITE,
		"hand_size": 1,
		"fixed_order": false,
		"hp": roundi(42 * hp_scale),
		"atk": roundi(11 * hp_scale),
		"range": 2,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.ZEALOT,
		"sin": Card.Sin.PRIDE,
		"color": Color(0.92, 0.74, 0.36),
		"pos": pos,
		"cleanse_every": 2,
		"deck_cards": [
			_make_enemy_card("Rally the Faithful", [Card.Sin.PRIDE], [Fx.buff_allies(0, 0, 2), Fx.shield(6)], 6, "e_inq_guard"),
			_make_enemy_card("Judgment Brand", [Card.Sin.WRATH, Card.Sin.PRIDE], [Fx.move(1), Fx.damage(12, 2), Fx.burn(3, 2)], 7, "e_inq_brand", true),
		],
	}

static func create_elite_golem(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	# Elite with fixed cycle leading into Signature card
	return {
		"name": "Gilded Golem",
		"tier": Unit.EnemyTier.ELITE,
		"hand_size": 2,
		"fixed_order": true,
		"hp": roundi(42 * hp_scale),
		"atk": roundi(9 * hp_scale),
		"range": 1,
		"base_weight": 9,
		"ai_targeting": Unit.AITargeting.RIVAL,
		"sin": Card.Sin.GREED,
		"color": Color(0.94, 0.74, 0.18),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Heavy Guard", [Card.Sin.GREED], [Fx.shield(12)], 6, "e_golem_guard"),
			_make_enemy_card("Vault Slam", [Card.Sin.GREED], [Fx.damage(10, 1), Fx.push(1, 1)], 6, "e_vault_slam"),
			_make_enemy_card("Midas' Judgment", [Card.Sin.GREED, Card.Sin.PRIDE], [Fx.damage(18, 2), Fx.push(2, 2)], 10, "e_midas_judgment", true),
		],
	}

static func create_elite_duelist(pos: Vector2i, hp_scale: float = 1.0) -> Dictionary:
	return {
		"name": "Crimson Duelist",
		"tier": Unit.EnemyTier.ELITE,
		"hand_size": 2,
		"fixed_order": false,
		"hp": roundi(36 * hp_scale),
		"atk": roundi(9 * hp_scale),
		"range": 2,
		"base_weight": 7,
		"ai_targeting": Unit.AITargeting.ZEALOT,
		"sin": Card.Sin.WRATH,
		"color": Color(0.95, 0.24, 0.20),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Flaming Slash", [Card.Sin.WRATH], [Fx.damage(9, 1)], 5, "e_flame_slash"),
			_make_enemy_card("Blade Step", [Card.Sin.WRATH], [Fx.move(3), Fx.elusive(1), Fx.thorns(3)], 4, "e_blade_step"),
			_make_enemy_card("Brand Thrust", [Card.Sin.WRATH], [Fx.damage(7, 2), Fx.burn(3, 2)], 5, "e_brand_thrust"),
			_make_enemy_card("Incendio's Reckoning", [Card.Sin.WRATH], [Fx.damage(16, 2), Fx.burn(3, 2)], 9, "e_incendio_reckoning", true),
		],
	}

static func create_boss_hubris(pos: Vector2i) -> Dictionary:
	return {
		"name": "Hubris, Lord of Pride",
		"lore": "Once the First Witness of the Seven; he keeps the final throne swept for no one.",
		"gimmick": "Gains +2 STR every 2 turns—and +2 STR / +6 SHD if you fail to wound him. Commands sweeping shockwaves, ring halos, and global decrees!",
		"tier": Unit.EnemyTier.BOSS,
		"hand_size": 2,
		"fixed_order": false,
		"scale_str_every": 2,
		"scale_str_amount": 2,
		"scale_if_not_damaged": true,
		"hp": 64,
		"atk": 11,
		"range": 3,
		"base_weight": 7,
		"sin": Card.Sin.PRIDE,
		"color": Color(0.70, 0.35, 0.92),
		"pos": pos,
		"deck_cards": [
			_make_enemy_card("Hubris Mantle", [Card.Sin.PRIDE], [Fx.shield(12), Fx.strength(2), Fx.damage(10, 2, 0, TargetType.AreaType.RING, 2)], 5, "e_hubris_mantle"),
			_make_enemy_card("Crown's Decree", [Card.Sin.PRIDE], [Fx.move(1), Fx.damage(11, 7, 0, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.push(1, 7, TargetType.AreaType.ALL_IN_RANGE, 7)], 6, "e_crowns_decree"),
			_make_enemy_card("Regal Stride", [Card.Sin.PRIDE], [Fx.move(3), Fx.shield(8), Fx.lifesteal_damage(10, 2, 50, TargetType.AreaType.CONE, 0)], 5, "e_regal_stride"),
			_make_enemy_card("Peerless Verdict", [Card.Sin.PRIDE], [Fx.move(1), Fx.damage(19, 2, 0, TargetType.AreaType.ALL_IN_RANGE, 2), Fx.push(2, 2, TargetType.AreaType.ALL_IN_RANGE, 2)], 9, "e_peerless_verdict", true),
		],
	}

static func get_bosses_for_sin(sin_type: int, pos: Vector2i = Vector2i(2, 0), hp_scale: float = 1.0) -> Array[Dictionary]:
	match sin_type:
		Card.Sin.LUST:
			return [
				{
					"name": "Lilith, Velvet Sovereign",
					"lore": "She danced the seal shut on the First Gate—and kept the key in her sleeve.",
					"gimmick": "Elusive lifesteal whirlwind! Pulls victims from afar, spins through ALL adjacent hexes, and gains +2 STR & +6 SHD if left unwounded.",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_if_not_damaged": true,
					"hp": roundi(52 * hp_scale), "atk": roundi(9 * hp_scale), "range": 2, "base_weight": 5,
					"sin": Card.Sin.LUST, "color": Color(0.92, 0.28, 0.64), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Velvet Pirouette", [Card.Sin.LUST], [Fx.move(2), Fx.lifesteal_damage(9, 1, 50, TargetType.AreaType.ALL_IN_RANGE, 1)], 4, "b_lilith_waltz"),
						_make_enemy_card("Silk Mirage", [Card.Sin.LUST], [Fx.move(2), Fx.elusive(1), Fx.shield(7), Fx.damage(6, 1, 0, TargetType.AreaType.ALL_IN_RANGE, 1)], 4, "b_lilith_mirage"),
						_make_enemy_card("Siren's Embrace", [Card.Sin.LUST], [Fx.pull(2, 5), Fx.lifesteal_damage(12, 2, 50)], 6, "b_lilith_embrace", true),
					],
				},
				{
					"name": "Asmodeus, Siren Chorister",
					"lore": "Still sings the lullaby that put the Choir to sleep.",
					"gimmick": "Global chorus caster! Strikes ALL players on the map, summons Whisper Imps, and slips Obsessions every 2 turns (holding one deals 4 dmg & grants +2 STR).",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"hp": roundi(48 * hp_scale), "atk": roundi(8 * hp_scale), "range": 4, "base_weight": 6,
					"sin": Card.Sin.LUST, "color": Color(0.84, 0.24, 0.56), "pos": pos,
					"add_obsession_every": 2,
					"enrage_on_obsession": true,
					"deck_cards": [
						_make_enemy_card("Chorus of Longing", [Card.Sin.LUST], [Fx.damage(6, 7, 0, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.vulnerable(1, 7)], 5, "b_asmo_note"),
						_make_enemy_card("Fluttering Veil", [Card.Sin.LUST], [Fx.move(3), Fx.shield(9), Fx.summon_enemy("imp", 1)], 5, "b_asmo_veil"),
						_make_enemy_card("Obsessive Aria", [Card.Sin.LUST], [Fx.move(1), Fx.damage(12, 3, 0, TargetType.AreaType.CONE, 0), Fx.burn(2, 3, TargetType.AreaType.CONE, 0)], 7, "b_asmo_aria", true),
					],
				},
			]
		Card.Sin.GLUTTONY:
			var glutus_burst := Fx.damage(20, 2, 0, TargetType.AreaType.RADIUS, 1)
			glutus_burst.bonus_area_size_per_strength = 2
			return [
				{
					"name": "Glutus, the Endless Maw",
					"large_boss": true,
					"lore": "Swallowed the banquet hall, the cooks, and the bell that called supper.",
					"gimmick": "Fixed Gorge (Pulls all nearby) → Devouring Bite (100% Lifesteal) → Cataclysmic Burst (AoE swells +1 Radius per 2 STR)!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": true,
					"hp": roundi(68 * hp_scale), "atk": roundi(10 * hp_scale), "range": 2, "base_weight": 7,
					"sin": Card.Sin.GLUTTONY, "color": Color(0.55, 0.78, 0.20), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Gorge", [Card.Sin.GLUTTONY], [Fx.pull(1, 4, TargetType.AreaType.ALL_IN_RANGE, 4), Fx.heal(8), Fx.strength(2)], 5, "b_glutus_gorge1"),
						_make_enemy_card("Devouring Bite", [Card.Sin.GLUTTONY], [Fx.move(1), Fx.lifesteal_damage(12, 2, 100), Fx.strength(2)], 5, "b_glutus_gorge2"),
						_make_enemy_card("Cataclysmic Burst", [Card.Sin.GLUTTONY, Card.Sin.WRATH], [Fx.move(1), glutus_burst], 9, "b_glutus_burst", true),
					],
				},
				{
					"name": "Baelzebub, Plague Kettle",
					"large_boss": true,
					"lore": "A cauldron forged to boil away memory itself.",
					"gimmick": "Boiling 2-hex aura & Husk summoner. Gains +2 STR every 2 turns—and +2 more if you leave its Shield unbroken!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_str_every": 2, "scale_str_amount": 2, "scale_if_shield_kept": 2,
					"hp": roundi(74 * hp_scale), "atk": roundi(14 * hp_scale), "range": 2, "base_weight": 9,
					"sin": Card.Sin.GLUTTONY, "color": Color(0.46, 0.68, 0.18), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Boiling Spill", [Card.Sin.GLUTTONY], [Fx.move(1), Fx.damage(12, 2, 0, TargetType.AreaType.ALL_IN_RANGE, 2), Fx.burn(2, 2, TargetType.AreaType.ALL_IN_RANGE, 2)], 7, "b_bael_spill"),
						_make_enemy_card("Swarm the Rim", [Card.Sin.GLUTTONY], [Fx.shield(12), Fx.thorns(4), Fx.summon_enemy("husk", 2)], 6, "b_bael_crust"),
						_make_enemy_card("Vile Surge", [Card.Sin.GLUTTONY], [Fx.move(1), Fx.lifesteal_damage(16, 2, 50, TargetType.AreaType.CONE, 0)], 9, "b_bael_crush", true),
					],
				},
			]
		Card.Sin.WRATH:
			return [
				{
					"name": "Incendio, Ember Tyrant",
					"lore": "Refused to let the first ember die when the sky went dark.",
					"gimmick": "Ignites 1 hex into an Ember Pit each turn. Sweeps lines of flame, scorches all adjacent tiles, and triggers global heatwaves!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"ai_targeting": Unit.AITargeting.ZEALOT,
					"hp": roundi(58 * hp_scale), "atk": roundi(11 * hp_scale), "range": 3, "base_weight": 7,
					"sin": Card.Sin.WRATH, "color": Color(0.95, 0.24, 0.18), "pos": pos,
					"ignite_hex_every": 1,
					"deck_cards": [
						_make_enemy_card("Flame Wave", [Card.Sin.WRATH], [Fx.move(1), Fx.damage(11, 4, 0, TargetType.AreaType.LINE, 4), Fx.burn(3, 4, TargetType.AreaType.LINE, 4)], 5, "b_inc_lash"),
						_make_enemy_card("Stoke the Furnace", [Card.Sin.WRATH], [Fx.strength(2), Fx.shield(8), Fx.damage(8, 1, 0, TargetType.AreaType.ALL_IN_RANGE, 1), Fx.burn(2, 1, TargetType.AreaType.ALL_IN_RANGE, 1)], 5, "b_inc_stoke"),
						_make_enemy_card("Solar Eruption", [Card.Sin.WRATH], [Fx.damage(9, 7, 0, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.burn(2, 7, TargetType.AreaType.ALL_IN_RANGE, 7)], 9, "b_inc_erupt", true),
					],
				},
				{
					"name": "Cindermaw, Berserker",
					"large_boss": true,
					"lore": "Every scar on his chest is a challenger who almost broke the line.",
					"gimmick": "Enrages (+1 STR) on every hit taken! Cleaves ALL adjacent hexes, drags prey in, and heals off cone rampages.",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_str_on_hit_taken": 1,
					"hp": roundi(64 * hp_scale), "atk": roundi(16 * hp_scale), "range": 2, "base_weight": 8,
					"sin": Card.Sin.WRATH, "color": Color(0.86, 0.18, 0.16), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Iron Hide", [Card.Sin.WRATH], [Fx.pull(2, 4), Fx.thorns(5), Fx.shield(10)], 5, "b_cm_hide"),
						_make_enemy_card("Whirlwind Cleave", [Card.Sin.WRATH], [Fx.move(2), Fx.damage(15, 1, 0, TargetType.AreaType.ALL_IN_RANGE, 1), Fx.vulnerable(1, 1)], 7, "b_cm_split"),
						_make_enemy_card("Bloody Rampage", [Card.Sin.WRATH], [Fx.move(1), Fx.lifesteal_damage(19, 2, 50, TargetType.AreaType.CONE, 0)], 9, "b_cm_rampage", true),
					],
				},
			]
		Card.Sin.ENVY:
			return [
				{
					"name": "Malifis, Hollow Mirror",
					"lore": "Polished from the frame of a mirror that looked upward once too often.",
					"gimmick": "Cleanses debuffs every 2 turns and turns kept Shield into +2 STR. Fires piercing mirror lines and distance-2 ring novas!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_if_shield_kept": 2,
					"hp": roundi(56 * hp_scale), "atk": roundi(10 * hp_scale), "range": 4, "base_weight": 7,
					"sin": Card.Sin.ENVY, "color": Color(0.24, 0.78, 0.64), "pos": pos,
					"cleanse_every": 2,
					"deck_cards": [
						_make_enemy_card("Prismatic Beam", [Card.Sin.ENVY], [Fx.move(1), Fx.damage(12, 4, 0, TargetType.AreaType.LINE, 4), Fx.vulnerable(2, 4)], 4, "b_mal_glare"),
						_make_enemy_card("Mirror Nova", [Card.Sin.ENVY], [Fx.shield(12), Fx.strength(1), Fx.damage(11, 2, 0, TargetType.AreaType.RING, 2)], 5, "b_mal_polish"),
						_make_enemy_card("Shattered Double", [Card.Sin.ENVY], [Fx.lifesteal_damage(13, 4, 50, TargetType.AreaType.ALL_IN_RANGE, 4)], 8, "b_mal_double", true),
					],
				},
				{
					"name": "Siren of Spite",
					"lore": "Envies even the footsteps that pass her door.",
					"gimmick": "Slippery ranged harasser! Blasts all players within 4 hexes, shoves away anyone who closes in, and scales +2 STR if unwounded.",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_str_every": 2, "scale_str_amount": 1, "scale_if_not_damaged": true,
					"hp": roundi(50 * hp_scale), "atk": roundi(9 * hp_scale), "range": 4, "base_weight": 5,
					"sin": Card.Sin.ENVY, "color": Color(0.18, 0.68, 0.56), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Envious Volley", [Card.Sin.ENVY], [Fx.damage(8, 4, 0, TargetType.AreaType.ALL_IN_RANGE, 4), Fx.vulnerable(1, 4)], 4, "b_sos_dart"),
						_make_enemy_card("Sidestep Jeer", [Card.Sin.ENVY], [Fx.push(2, 1, TargetType.AreaType.ALL_IN_RANGE, 1), Fx.move(3), Fx.shield(7)], 3, "b_sos_jeer"),
						_make_enemy_card("Green Tempest", [Card.Sin.ENVY], [Fx.move(1), Fx.damage(13, 4, 0, TargetType.AreaType.RADIUS, 1), Fx.burn(2, 4, TargetType.AreaType.RADIUS, 1)], 6, "b_sos_tempest", true),
					],
				},
			]
		Card.Sin.GREED:
			return [
				{
					"name": "Midas, Gilded Collector",
					"lore": "Counts every soul that ever hesitated at the gate.",
					"gimmick": "Global dragnet & soul-taxing juggernaut! Pulls ALL players inward, steals Souls, and turns surviving Shield into +2 STR.",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_if_shield_kept": 2,
					"hp": roundi(64 * hp_scale), "atk": roundi(10 * hp_scale), "range": 4, "base_weight": 7,
					"sin": Card.Sin.GREED, "color": Color(0.95, 0.78, 0.22), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Gilded Dragnet", [Card.Sin.GREED], [Fx.pull(2, 5, TargetType.AreaType.ALL_IN_RANGE, 5), Fx.damage(7, 5, 0, TargetType.AreaType.ALL_IN_RANGE, 5)], 5, "b_mid_snare"),
						_make_enemy_card("Bullion Shell", [Card.Sin.GREED], [Fx.shield(14), Fx.thorns(4), Fx.steal_souls(12)], 6, "b_mid_shell"),
						_make_enemy_card("Golden Verdict", [Card.Sin.GREED], [Fx.move(1), Fx.damage(18, 1, 0, TargetType.AreaType.ALL_IN_RANGE, 1), Fx.push(1, 1, TargetType.AreaType.ALL_IN_RANGE, 1)], 9, "b_mid_verdict", true),
					],
				},
				{
					"name": "Mammon, Debt Broker",
					"lore": "Holds the ledger written in soot—no debt here is ever forgiven.",
					"gimmick": "Soul-draining usurer! Siphons HP from all nearby players, adds Burdens, and gains +2 STR & +6 SHD whenever you exhaust a card!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"hp": roundi(58 * hp_scale), "atk": roundi(9 * hp_scale), "range": 3, "base_weight": 7,
					"sin": Card.Sin.GREED, "color": Color(0.88, 0.68, 0.16), "pos": pos,
					"add_burden_every": 2,
					"buff_on_exhaust": true,
					"deck_cards": [
						_make_enemy_card("Collect Interest", [Card.Sin.GREED], [Fx.lifesteal_damage(9, 3, 50, TargetType.AreaType.ALL_IN_RANGE, 3), Fx.shield(8)], 5, "b_mam_int"),
						_make_enemy_card("Foreclose", [Card.Sin.GREED], [Fx.move(1), Fx.damage(12, 2, 0, TargetType.AreaType.CONE, 0), Fx.steal_souls(10)], 5, "b_mam_fore"),
						_make_enemy_card("Crushing Debt", [Card.Sin.GREED], [Fx.move(1), Fx.damage(17, 3, 0, TargetType.AreaType.RADIUS, 1)], 8, "b_mam_debt", true),
					],
				},
			]
		Card.Sin.SLOTH:
			return [
				{
					"name": "Torporus, Mire Colossus",
					"large_boss": true,
					"lore": "Was awake when the stones were laid. Chose never to rise again.",
					"gimmick": "Earthquake titan! Shatters all tiles within 2 hexes, drags everyone closer, and permanently weighs down your hand!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"hp": roundi(78 * hp_scale), "atk": roundi(17 * hp_scale), "range": 2, "base_weight": 9,
					"sin": Card.Sin.SLOTH, "color": Color(0.45, 0.50, 0.78), "pos": pos,
					"deck_cards": [
						_make_enemy_card("Tectonic Quake", [Card.Sin.SLOTH], [Fx.move(1), Fx.damage(15, 2, 0, TargetType.AreaType.ALL_IN_RANGE, 2)], 8, "b_tor_slam"),
						_make_enemy_card("Stone Slumber", [Card.Sin.SLOTH], [Fx.shield(16), Fx.pull(1, 4, TargetType.AreaType.ALL_IN_RANGE, 4)], 7, "b_tor_slumb"),
						_make_enemy_card("Mire's Drag", [Card.Sin.SLOTH], [Fx.shield(10), Fx.increase_weight(1, Effect.Duration.THIS_COMBAT, true)], 7, "b_tor_mire"),
						_make_enemy_card("Mountain Fall", [Card.Sin.SLOTH], [Fx.move(1), Fx.damage(22, 2, 0, TargetType.AreaType.RADIUS, 1), Fx.push(2, 2, TargetType.AreaType.RADIUS, 1)], 10, "b_tor_fall", true),
					],
				},
				{
					"name": "Morphea, Dream Weaver",
					"lore": "Weaves excuses out of mist until pilgrims forget why they climbed.",
					"gimmick": "Global dream-fog & 100% lifesteal siphon! Adds Burdens every 2 turns and turns kept Shield into +2 STR.",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_if_shield_kept": 2,
					"hp": roundi(60 * hp_scale), "atk": roundi(9 * hp_scale), "range": 4, "base_weight": 7,
					"sin": Card.Sin.SLOTH, "color": Color(0.54, 0.46, 0.82), "pos": pos,
					"add_burden_every": 2,
					"deck_cards": [
						_make_enemy_card("Drowsy Fog", [Card.Sin.SLOTH], [Fx.shield(10), Fx.damage(7, 7, 0, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.vulnerable(1, 7)], 5, "b_mor_mist"),
						_make_enemy_card("Nightmare Siphon", [Card.Sin.SLOTH], [Fx.move(1), Fx.lifesteal_damage(11, 4, 100, TargetType.AreaType.LINE, 4)], 5, "b_mor_eye"),
						_make_enemy_card("Endless Dream", [Card.Sin.SLOTH], [Fx.move(1), Fx.shield(16), Fx.damage(15, 3, 0, TargetType.AreaType.RADIUS, 1)], 8, "b_mor_dream", true),
					],
				},
			]
		_: # PRIDE
			return [
				create_boss_hubris(pos),
				{
					"name": "Lucifer, Morning Star",
					"lore": "Still wears a sliver of the dawn he fell out of.",
					"gimmick": "Cleanses debuffs every 2 turns and scales +2 STR. Unleashes piercing lances, distance-2 radiant halos, and global Dawnbreaker judgment!",
					"tier": Unit.EnemyTier.BOSS, "hand_size": 2, "fixed_order": false,
					"scale_str_every": 3, "scale_str_amount": 2, "scale_if_shield_kept": 2,
					"hp": roundi(66 * hp_scale), "atk": roundi(12 * hp_scale), "range": 4, "base_weight": 6,
					"sin": Card.Sin.PRIDE, "color": Color(0.92, 0.72, 0.98), "pos": pos,
					"cleanse_every": 2,
					"deck_cards": [
						_make_enemy_card("Starlight Lance", [Card.Sin.PRIDE], [Fx.move(1), Fx.damage(13, 5, 0, TargetType.AreaType.LINE, 5), Fx.vulnerable(2, 5)], 5, "b_luc_lance"),
						_make_enemy_card("Radiant Halo", [Card.Sin.PRIDE], [Fx.shield(12), Fx.strength(2), Fx.damage(14, 2, 0, TargetType.AreaType.RING, 2)], 5, "b_luc_mantle"),
						_make_enemy_card("Dawnbreaker", [Card.Sin.PRIDE], [Fx.lifesteal_damage(11, 7, 50, TargetType.AreaType.ALL_IN_RANGE, 7), Fx.push(1, 7, TargetType.AreaType.ALL_IN_RANGE, 7)], 9, "b_luc_dawn", true),
					],
				},
			]

static func pick_boss_for_sin(sin_type: int, pos: Vector2i = Vector2i(2, 0), hp_scale: float = 1.0) -> Dictionary:
	var pool := get_bosses_for_sin(sin_type, pos, hp_scale)
	return pool[randi() % pool.size()]

static func get_encounter_templates() -> Array[Dictionary]:
	# Difficulty-gated static encounters (A-I) shuffled per run, each with a distinct identity & synergy.
	return [
		{
			"id": "A", "name": "Velvet Ambush", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_standard_succubus(Vector2i(2, -1), s), create_standard_hellhound(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Velvet Alcove",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-1, -2), Vector2i(1, 2),
				],
				"removed_cells_mp34": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.MIRROR_SHARD,
				},
			},
		},
		{
			"id": "B", "name": "Cinder Choir", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_chaff_imp(Vector2i(2, -1), s), create_chaff_wisp(Vector2i(3, 0), s), create_support_acolyte(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Choir Nave",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"removed_cells_mp34": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.EMBER_PIT,
					Vector2i(1, 1): HexField.TileObject.BELL_OF_ASH,
				},
			},
		},
		{
			"id": "C", "name": "The Swelling Maw", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_glutton(Vector2i(2, 0), s), create_standard_plague_doctor(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Gullet",
				"removed_cells": [
					Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(0, -3), Vector2i(1, -3),
					Vector2i(-3, 2), Vector2i(-3, 3), Vector2i(-2, 2), Vector2i(-2, 3), Vector2i(-1, 3),
					Vector2i(0, 3), Vector2i(1, 2),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(1, -1): HexField.TileObject.SOUL_URN,
				},
			},
		},
		{
			"id": "D", "name": "Pyre Breakers", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_brute(Vector2i(2, -1), s), create_chaff_wisp(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Burning Bridge",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.EMBER_PIT,
					Vector2i(1, -1): HexField.TileObject.EMBER_PIT,
					Vector2i(-1, 1): HexField.TileObject.EMBER_PIT,
					Vector2i(0, 1): HexField.TileObject.EMBER_PIT,
				},
			},
		},
		{
			"id": "E", "name": "Mirror & Mire", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_wraith(Vector2i(2, -1), s), create_standard_drowsy(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Sunken Ring",
				"removed_cells": [
					Vector2i(0, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 1),
				],
				"objects": {
					Vector2i(0, -2): HexField.TileObject.MIRROR_SHARD,
					Vector2i(0, 2): HexField.TileObject.CURSED_MIRE,
					Vector2i(-1, 2): HexField.TileObject.CURSED_MIRE,
				},
			},
		},
		{
			"id": "F", "name": "Vault Guardians", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_golem(Vector2i(2, 0), s), create_support_acolyte(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Bastion Gate",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-3, 2), Vector2i(3, -2),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(0, 1): HexField.TileObject.CRACKED_PILLAR,
				},
			},
		},
		{
			"id": "G", "name": "Executioner's Court", "min_diff": 3, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_duelist(Vector2i(2, -1), s), create_standard_wraith(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Executioner's Hourglass",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3),
					Vector2i(0, -2), Vector2i(1, -2),
					Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-1, 2), Vector2i(0, 2),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.MIRROR_SHARD,
					Vector2i(1, 0): HexField.TileObject.BELL_OF_ASH,
				},
			},
		},
		{
			"id": "H", "name": "The Heist", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_soul_mimic(Vector2i(2, 0), s), create_support_acolyte(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Pillar Vault",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(0, 3),
					Vector2i(-2, -1), Vector2i(1, 2),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(0, 2): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(1, -2): HexField.TileObject.SOUL_URN,
					Vector2i(-1, 2): HexField.TileObject.SOUL_URN,
					Vector2i(2, -2): HexField.TileObject.SOUL_URN,
				},
			},
		},
		{
			"id": "I", "name": "Procession of Ash", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_summoner_censer(Vector2i(3, 0), s), create_chaff_husk(Vector2i(1, -1), s)],
			"map_layout": {
				"layout_name": "The Procession Causeway",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2), Vector2i(2, -2), Vector2i(3, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.BELL_OF_ASH,
					Vector2i(2, 0): HexField.TileObject.SOUL_URN,
				},
			},
		},
		{
			"id": "J", "name": "Kennel of Cinders", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_standard_hellhound(Vector2i(2, -1), s), create_standard_hellhound(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Twin Spans",
				"removed_cells": [
					Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0),
					Vector2i(0, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, -2): HexField.TileObject.EMBER_PIT,
					Vector2i(0, 2): HexField.TileObject.EMBER_PIT,
				},
			},
		},
		{
			"id": "K", "name": "Siren's Reach", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_standard_siren(Vector2i(3, -1), s), create_standard_spider(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Abyssal Crossing",
				"objects": {
					Vector2i(0, 0): HexField.TileObject.ABYSS_PIT,
					Vector2i(1, -1): HexField.TileObject.ABYSS_PIT,
					Vector2i(0, 1): HexField.TileObject.ABYSS_PIT,
				},
			},
		},
		{
			"id": "L", "name": "Blood Tithe", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_standard_leech(Vector2i(2, 0), s), create_standard_plague_doctor(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Crimson Gutter",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"removed_cells_mp34": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(1, -1): HexField.TileObject.SOUL_URN,
				},
			},
		},
		{
			"id": "M", "name": "Spire Sentinels", "min_diff": 1, "max_diff": 2,
			"build": func(s: float) -> Array: return [create_standard_gargoyle(Vector2i(2, 0), s), create_chaff_wisp(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Wall of Fire",
				"objects": {
					Vector2i(1, -2): HexField.TileObject.EMBER_PIT,
					Vector2i(1, -1): HexField.TileObject.EMBER_PIT,
					Vector2i(1, 2): HexField.TileObject.EMBER_PIT,
					Vector2i(0, 1): HexField.TileObject.MIRROR_SHARD,
				},
			},
		},
		{
			"id": "N", "name": "The Brood Nest", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_spider(Vector2i(3, -1), s), create_standard_spider(Vector2i(2, 1), s), create_standard_centipede(Vector2i(1, 0), s)],
			"map_layout": {
				"layout_name": "The Mire Web",
				"objects": {
					Vector2i(0, -1): HexField.TileObject.CURSED_MIRE,
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(0, 1): HexField.TileObject.CURSED_MIRE,
					Vector2i(1, -1): HexField.TileObject.CURSED_MIRE,
					Vector2i(-1, 1): HexField.TileObject.CURSED_MIRE,
				},
			},
		},
		{
			"id": "O", "name": "Pestilent Choir", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_plague_doctor(Vector2i(3, -1), s), create_support_acolyte(Vector2i(2, 1), s), create_chaff_husk(Vector2i(1, 0), s)],
			"map_layout": {
				"layout_name": "The Quarantine Ward",
				"removed_cells": [
					Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(0, -3), Vector2i(1, -3),
					Vector2i(-3, 2), Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(2, -3), Vector2i(3, -3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(1, -1): HexField.TileObject.CURSED_MIRE,
				},
			},
		},
		{
			"id": "P", "name": "Bell & Blade", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_summoner_censer(Vector2i(3, 0), s), create_standard_hellhound(Vector2i(2, -1), s)],
			"map_layout": {
				"layout_name": "The Belfry Ledge",
				"removed_cells": [
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.BELL_OF_ASH,
					Vector2i(1, 0): HexField.TileObject.EMBER_PIT,
				},
			},
		},
		{
			"id": "Q", "name": "Web of Greed", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_soul_mimic(Vector2i(2, 0), s), create_standard_spider(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Gilded Snare",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(0, 3),
					Vector2i(0, 0), Vector2i(-1, -2), Vector2i(1, 2),
				],
				"objects": {
					Vector2i(1, -1): HexField.TileObject.SOUL_URN,
					Vector2i(0, 1): HexField.TileObject.CURSED_MIRE,
				},
			},
		},
		{
			"id": "R", "name": "Twin Gargoyles", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_gargoyle(Vector2i(2, -1), s), create_standard_gargoyle(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Powder Room",
				"objects": {
					Vector2i(1, 0): HexField.TileObject.BOMB_KEG,
					Vector2i(0, -1): HexField.TileObject.BOMB_KEG,
					Vector2i(0, 2): HexField.TileObject.BOMB_KEG,
					Vector2i(2, 0): HexField.TileObject.BOMB_KEG,
				},
			},
		},
		{
			"id": "S", "name": "Skittering Inferno", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_centipede(Vector2i(2, -1), s), create_standard_brute(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Ash Tunnel",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"removed_cells_mp34": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.BOMB_KEG,
					Vector2i(1, -1): HexField.TileObject.EMBER_PIT,
				},
			},
		},
		{
			"id": "T", "name": "Lantern & Scythe", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_summoner_censer(Vector2i(3, 0), s), create_standard_reaper(Vector2i(2, -1), s)],
			"map_layout": {
				"layout_name": "The Choke Gallery",
				"objects": {
					Vector2i(0, -2): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(0, 2): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(1, 0): HexField.TileObject.BELL_OF_ASH,
				},
			},
		},
		{
			"id": "U", "name": "The Drain", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_leech(Vector2i(2, -1), s), create_standard_drowsy(Vector2i(2, 1), s), create_chaff_imp(Vector2i(3, 0), s)],
			"map_layout": {
				"layout_name": "The Siphon Basin",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-2, -1), Vector2i(1, 2),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(0, 1): HexField.TileObject.ABYSS_PIT,
				},
			},
		},
		{
			"id": "V", "name": "Execution Block", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_executioner(Vector2i(2, 0), s), create_standard_plague_doctor(Vector2i(3, -1), s)],
			"map_layout": {
				"layout_name": "The Scaffold",
				"objects": {
					Vector2i(0, -2): HexField.TileObject.ABYSS_PIT,
					Vector2i(1, -2): HexField.TileObject.ABYSS_PIT,
					Vector2i(0, 2): HexField.TileObject.EMBER_PIT,
					Vector2i(-1, 2): HexField.TileObject.EMBER_PIT,
					Vector2i(0, 0): HexField.TileObject.BOMB_KEG,
				},
			},
		},
		{
			"id": "W", "name": "Inquisition Vanguard", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_inquisitor(Vector2i(2, 0), s), create_standard_hellhound(Vector2i(2, -2), s)],
			"map_layout": {
				"layout_name": "The Pillory Steps",
				"removed_cells": [
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(0, -3),
				],
				"removed_cells_mp34": [
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-2, -1), Vector2i(0, -3),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(1, 0): HexField.TileObject.EMBER_PIT,
				},
			},
		},
		{
			"id": "X", "name": "Feast of Leeches", "min_diff": 2, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_glutton(Vector2i(2, 0), s), create_standard_leech(Vector2i(2, -2), s)],
			"map_layout": {
				"layout_name": "The Leech Trench",
				"removed_cells": [
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(3, -3),
				],
				"objects": {
					Vector2i(0, 0): HexField.TileObject.CURSED_MIRE,
					Vector2i(1, -1): HexField.TileObject.CURSED_MIRE,
				},
			},
		},
		{
			"id": "Y", "name": "Choir of Iron", "min_diff": 3, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_inquisitor(Vector2i(2, 0), s), create_support_acolyte(Vector2i(3, -1), s), create_chaff_wisp(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Iron Cross",
				"removed_cells": [
					Vector2i(2, -3), Vector2i(3, -3), Vector2i(2, -2), Vector2i(3, -2),
					Vector2i(-3, 2), Vector2i(-2, 2), Vector2i(-3, 3), Vector2i(-2, 3),
					Vector2i(-2, -1), Vector2i(-1, -2),
					Vector2i(1, 2), Vector2i(0, 3),
				],
				"objects": {
					Vector2i(0, -2): HexField.TileObject.SOUL_URN,
					Vector2i(0, 0): HexField.TileObject.BELL_OF_ASH,
				},
			},
		},
		{
			"id": "Z", "name": "Court of Blades", "min_diff": 3, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_elite_executioner(Vector2i(2, -1), s), create_elite_duelist(Vector2i(2, 0), s)],
			"map_layout": {
				"layout_name": "The Shattered Stair",
				"removed_cells": [
					Vector2i(-2, -1), Vector2i(-1, -2), Vector2i(0, -3), Vector2i(1, -3),
					Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 2), Vector2i(2, 1),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(0, 1): HexField.TileObject.CRACKED_PILLAR,
				},
			},
		},
		{
			"id": "AA", "name": "Reaper's Harvest", "min_diff": 3, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_reaper(Vector2i(2, -1), s), create_standard_wraith(Vector2i(3, 0), s), create_standard_siren(Vector2i(2, 1), s)],
			"map_layout": {
				"layout_name": "The Scythe Gallery",
				"removed_cells": [
					Vector2i(0, -3), Vector2i(1, -3), Vector2i(2, -3), Vector2i(3, -3),
					Vector2i(-1, 2), Vector2i(0, 2), Vector2i(1, 2),
					Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3),
					Vector2i(-1, 0),
				],
				"objects": {
					Vector2i(0, -1): HexField.TileObject.MIRROR_SHARD,
					Vector2i(1, 0): HexField.TileObject.ABYSS_PIT,
				},
			},
		},
		{
			"id": "AB", "name": "The Shackled Prisoner", "min_diff": 1, "max_diff": 3,
			"build": func(s: float) -> Array: return [create_standard_prisoner(Vector2i(2, 0), s)],
			"map_layout": {
				"layout_name": "The Shattered Cell",
				"objects": {
					Vector2i(1, 0): HexField.TileObject.MIRROR_SHARD,
					Vector2i(2, -1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(2, 1): HexField.TileObject.CRACKED_PILLAR,
					Vector2i(0, -1): HexField.TileObject.SOUL_URN,
				},
			},
		},
	]

static func pick_encounter_for_act(act_number: int, used_ids: Array[String]) -> Dictionary:
	var diff := 1 if act_number <= 1 else (2 if act_number == 2 else 3)
	var scale := 0.80 + float(act_number - 1) * 0.08
	var pool: Array[Dictionary] = []
	for t in get_encounter_templates():
		if diff >= t["min_diff"] and diff <= t["max_diff"] and not (t["id"] in used_ids):
			pool.append(t)
	if pool.is_empty():
		for t in get_encounter_templates():
			if not (t["id"] in used_ids):
				pool.append(t)
	if pool.is_empty():
		for t in get_encounter_templates():
			if diff >= t["min_diff"] and diff <= t["max_diff"]:
				pool.append(t)
	pool.shuffle()
	var chosen: Dictionary = pool[0]
	var enemies: Array = chosen["build"].call(scale)
	return {"id": chosen["id"], "name": chosen.get("name", ""), "enemies": enemies, "map_layout": chosen.get("map_layout", {})}
