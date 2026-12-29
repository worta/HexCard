extends Node

var player_unit: Node = null
var selected_character_name: String = "Fallen Sovereign"
var venial_sin: int = -1 # Secondary draftable Sin (-1 = unrestricted / Apostate)
var unlocked_draft_sins: Array[int] = [] # Additional Sins unlocked via events
var story_flags: Dictionary = {} # Recurring event-chain flags (cleared per run)
var current_level: Level = null
var deck: Array[Card] = []

var max_hp: int = 50
var current_hp: int = 50
var souls: int = 0
var corruption: int = 0
var sin_counts: Dictionary = {}
var current_act: int = 1
var cleared_nodes: Array[String] = []
var map_cleared_ids: Array[String] = []
var map_current_id: String = ""
var act_map_nodes: Array[Dictionary] = []
var act_map_act: int = -1
var unlocked_node_names: Array[String] = ["Act1_Lust"]
var active_node_name: String = ""
var run_active: bool = false
var run_won: bool = false
var is_tutorial_mode: bool = false
var tutorial_kind: String = "basic"
var boss_retry_used: bool = false
var boss_start_snapshot: Dictionary = {}
var bonus_strength: int = 0
var base_turn_weight: int = 4
var relics: Array[StringName] = []
var virtues: Array[StringName] = []
var used_event_ids: Array[StringName] = []
var used_encounter_ids: Array[String] = []
var apostate_crafted: bool = false
var apostate_card_name: String = "Apocrypha"
var apostate_card_specs: Array[Dictionary] = []
var apostate_upgrade_count: int = 0
var bestiary_seen: Dictionary = {} # boss_name -> true
var bestiary_defeated: Dictionary = {} # boss_name -> true
var unlocked_endings: Dictionary = {} # ending_name -> true
const BESTIARY_PATH := "user://bestiary.cfg"

func _load_bestiary() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(BESTIARY_PATH) != OK:
		return
	if cfg.has_section("seen"):
		for k in cfg.get_section_keys("seen"):
			bestiary_seen[k] = true
	if cfg.has_section("defeated"):
		for k in cfg.get_section_keys("defeated"):
			bestiary_defeated[k] = true
	if cfg.has_section("endings"):
		for k in cfg.get_section_keys("endings"):
			unlocked_endings[k] = true

func _save_bestiary() -> void:
	var cfg := ConfigFile.new()
	for k in bestiary_seen.keys():
		cfg.set_value("seen", str(k), true)
	for k in bestiary_defeated.keys():
		cfg.set_value("defeated", str(k), true)
	for k in unlocked_endings.keys():
		cfg.set_value("endings", str(k), true)
	cfg.save(BESTIARY_PATH)

func record_boss_seen(boss_name: String) -> void:
	if boss_name == "" or bestiary_seen.has(boss_name):
		return
	bestiary_seen[boss_name] = true
	_save_bestiary()

func record_boss_defeated(boss_name: String) -> void:
	if boss_name == "":
		return
	bestiary_seen[boss_name] = true
	bestiary_defeated[boss_name] = true
	_save_bestiary()
var run_stats: Dictionary = {}
var levels: Array[Level] = []

func _ready():
	_load_bestiary()
	_build_campaign_levels()
	reset_run("Fallen Sovereign", -1)

func _build_campaign_levels() -> void:
	levels.clear()
	var sin_meta: Dictionary = {
		Card.Sin.LUST: {"name": "The Abyss of Lust", "offer": "Accept forbidden lore (+1 Rare Lust card, +1 Corruption)."},
		Card.Sin.GLUTTONY: {"name": "The Pits of Gluttony", "offer": "Partake in the feast (+1 Strength permanently, +1 Corruption, -5 Max HP)."},
		Card.Sin.WRATH: {"name": "The Fires of Wrath", "offer": "Embrace the fury (+2 Strength, +2 Corruption, -8 HP)."},
		Card.Sin.ENVY: {"name": "The Descent of Envy", "offer": "Take the mirror (+1 Rare Envy card, +15 Souls, +1 Corruption)."},
		Card.Sin.GREED: {"name": "The Abyss of Greed", "offer": "Accept the gilded coin (+60 Souls, +10 HP, +1 Corruption)."},
		Card.Sin.SLOTH: {"name": "The Mire of Sloth", "offer": "Rest in the haze (Heal to full HP, +1 Corruption)."},
		Card.Sin.PRIDE: {"name": "The Depths of Pride", "offer": "Bow for dominion (+2 Strength, +2 Corruption)."},
	}
	var all_sins: Array[int] = [
		Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH,
		Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE,
	]
	all_sins.shuffle()
	var chosen_sins: Array[int] = all_sins.slice(0, 3)

	for i in range(chosen_sins.size()):
		var act_num := i + 1
		var sin_t: int = chosen_sins[i]
		var is_final := (act_num == 3)
		var hp_scale := 0.78 + float(i) * 0.18
		var boss_cfg := EnemyEncounters.pick_boss_for_sin(sin_t, Vector2i(2, 0), hp_scale)
		var boss_name: String = str(boss_cfg.get("name", "Boss"))
		var gimmick: String = str(boss_cfg.get("gimmick", ""))
		var meta: Dictionary = sin_meta[sin_t]
		var enemies_arr: Array = [boss_cfg]
		if is_final:
			enemies_arr.append(EnemyEncounters.create_chaff_wisp(Vector2i(2, -2), hp_scale))
		levels.append(_make_level(act_num, meta["name"], sin_t, boss_name, gimmick, meta["offer"], is_final, 3, enemies_arr))

	# Secret Act 4: unlocked after Act 3 if the player's Moral State is Pure
	var secret_scale := 1.26
	var secret_boss: Dictionary = {}
	for bcfg in EnemyEncounters.get_bosses_for_sin(Card.Sin.PRIDE, Vector2i(2, 0), secret_scale):
		if str(bcfg.get("name", "")) == "Lucifer, Morning Star":
			secret_boss = bcfg
			break
	if secret_boss.is_empty():
		secret_boss = EnemyEncounters.pick_boss_for_sin(Card.Sin.PRIDE, Vector2i(2, 0), secret_scale)
	var secret_enemies: Array = [secret_boss, EnemyEncounters.create_chaff_wisp(Vector2i(2, -2), secret_scale)]
	levels.append(_make_level(
		4,
		"The True Gate",
		Card.Sin.PRIDE,
		str(secret_boss.get("name", "Lucifer, Morning Star")),
		str(secret_boss.get("gimmick", "")),
		"Bow at the threshold (+2 Strength, +2 Corruption).",
		true,
		3,
		secret_enemies
	))

func _make_level(
	act_num: int,
	lvl_name: String,
	sin_t: int,
	demon: String,
	desc: String,
	offer: String,
	boss: bool,
	radius: int,
	enemies: Array
) -> Level:
	var l := Level.new()
	l.act_number = act_num
	l.level_name = lvl_name
	l.sin_type = sin_t
	l.demon_name = demon
	l.description = desc
	l.demon_offer = offer
	l.is_boss = boss
	l.board_radius = radius
	l.enemy_configs = enemies
	l.reward_souls = 60 if boss else 28 + act_num * 4
	return l

static func get_primary_sin_for_character(character_name: String) -> int:
	match character_name:
		"Velvet Dancer": return Card.Sin.LUST
		"Hollow Maw": return Card.Sin.GLUTTONY
		"Cinder Zealot", "Heretic": return Card.Sin.WRATH
		"Mirror Thief", "Turncoat": return Card.Sin.ENVY
		"Gilded Broker": return Card.Sin.GREED
		"Iron Sleeper": return Card.Sin.SLOTH
		"Fallen Sovereign", "Penitent": return Card.Sin.PRIDE
		_: return -1

func get_allowed_draft_sins() -> Array[int]:
	if selected_character_name == "Apostate" or has_relic(&"pact_third_sin"):
		return []
	var out: Array[int] = []
	var prim := get_primary_sin_for_character(selected_character_name)
	if prim >= 0:
		out.append(prim)
	if venial_sin >= 0 and not (venial_sin in out):
		out.append(venial_sin)
	for us in unlocked_draft_sins:
		if us >= 0 and not (us in out):
			out.append(us)
	return out

func unlock_draft_sin(sin_id: int) -> bool:
	if sin_id < 0 or selected_character_name == "Apostate":
		return false
	var cur := get_allowed_draft_sins()
	if sin_id in cur:
		return false
	unlocked_draft_sins.append(sin_id)
	return true

func reset_run(character_name: String = "Fallen Sovereign", chosen_venial_sin: int = -1) -> void:
	_build_campaign_levels()
	selected_character_name = character_name
	venial_sin = -1 if character_name == "Apostate" else chosen_venial_sin
	unlocked_draft_sins.clear()
	story_flags.clear()
	var st := Player.get_class_stats(character_name)
	max_hp = int(st.get("max_hp", 50))
	bonus_strength = int(st.get("strength", 0))
	base_turn_weight = int(st.get("base_weight", 4))
	match character_name:
		"Gilded Broker":
			souls = 45
		"Mirror Thief", "Turncoat", "Fallen Sovereign":
			souls = 25
		_:
			souls = 20
	current_hp = max_hp
	corruption = 0
	sin_counts.clear()
	for s in Card.Sin.values():
		sin_counts[s] = 0
	current_act = 1
	clear_boss_retry()
	cleared_nodes.clear()
	map_cleared_ids.clear()
	map_current_id = ""
	act_map_nodes.clear()
	act_map_act = -1
	unlocked_node_names = ["Act1_Lust"]
	active_node_name = ""
	run_active = true
	run_won = false
	relics.clear()
	virtues.clear()
	used_event_ids.clear()
	used_encounter_ids.clear()
	apostate_crafted = false
	apostate_card_name = "Apocrypha"
	apostate_card_specs.clear()
	apostate_upgrade_count = 0
	run_stats = {
		"outcome": "in_progress",
		"ending": "",
		"combats_won": 0,
		"turns_taken": 0,
		"cards_played": 0,
		"enemies_slain": 0,
		"damage_dealt": 0,
		"damage_taken": 0,
		"highest_act": 1,
	}
	deck = CardLibrary.create_starter_deck(character_name)
	current_level = levels[0] if levels.size() > 0 else null

func record_stat(stat_key: String, delta: int = 1) -> void:
	run_stats[stat_key] = int(run_stats.get(stat_key, 0)) + delta

func set_run_outcome(won: bool, ending: String = "") -> void:
	run_active = false
	run_won = won
	run_stats["outcome"] = "victory" if won else "defeat"
	run_stats["ending"] = ending
	run_stats["highest_act"] = maxi(int(run_stats.get("highest_act", 1)), current_act)
	if won and ending != "":
		unlocked_endings[ending] = true
		_save_bestiary()

func get_base_turn_weight_for_class(character_name: String) -> int:
	return int(Player.get_class_stats(character_name).get("base_weight", 4))

func clear_boss_retry() -> void:
	boss_retry_used = false
	boss_start_snapshot.clear()

func capture_boss_start_snapshot() -> void:
	var deck_copy: Array[Card] = []
	for c in deck:
		if c != null:
			deck_copy.append(c.duplicate(true) as Card)
	boss_start_snapshot = {
		"current_hp": current_hp,
		"max_hp": max_hp,
		"souls": souls,
		"corruption": corruption,
		"bonus_strength": bonus_strength,
		"base_turn_weight": base_turn_weight,
		"sin_counts": sin_counts.duplicate(true),
		"deck": deck_copy,
		"relics": relics.duplicate(),
		"virtues": virtues.duplicate(),
	}

func restore_boss_start_snapshot() -> bool:
	if boss_start_snapshot.is_empty():
		return false
	current_hp = int(boss_start_snapshot.get("current_hp", current_hp))
	max_hp = int(boss_start_snapshot.get("max_hp", max_hp))
	souls = int(boss_start_snapshot.get("souls", souls))
	corruption = int(boss_start_snapshot.get("corruption", corruption))
	bonus_strength = int(boss_start_snapshot.get("bonus_strength", bonus_strength))
	base_turn_weight = int(boss_start_snapshot.get("base_turn_weight", base_turn_weight))
	sin_counts = (boss_start_snapshot.get("sin_counts", {}) as Dictionary).duplicate(true)
	deck.clear()
	for c in boss_start_snapshot.get("deck", []):
		if c is Card:
			deck.append((c as Card).duplicate(true) as Card)
	relics.clear()
	for r in boss_start_snapshot.get("relics", []):
		relics.append(r)
	virtues.clear()
	for v in boss_start_snapshot.get("virtues", []):
		virtues.append(v)
	return true

func count_sin_in_deck(sin_type: int) -> int:
	var cnt := 0
	for c in deck:
		if c != null and (sin_type in c.sins):
			cnt += 1
	return cnt

func get_dominant_sin_name() -> String:
	var deck_counts: Dictionary = {}
	for c in deck:
		if c == null:
			continue
		for s in c.sins:
			var si := int(s)
			if Card.SIN_NAMES.has(si):
				deck_counts[si] = int(deck_counts.get(si, 0)) + 1
	var best_sin := -1
	var best_count := 0
	var best_played := -1
	for s in deck_counts.keys():
		var c: int = int(deck_counts[s])
		var played: int = int(sin_counts.get(s, 0))
		if c > best_count or (c == best_count and played > best_played):
			best_count = c
			best_played = played
			best_sin = int(s)
	if best_sin < 0:
		for s in sin_counts.keys():
			var c: int = int(sin_counts[s])
			if c > best_count:
				best_count = c
				best_sin = int(s)
	if best_sin < 0:
		return "None"
	return Card.SIN_NAMES.get(best_sin, "None")

func load_level(level_resource: Level, player_instance: Node = null) -> void:
	current_level = level_resource
	if player_instance != null:
		player_unit = player_instance

func record_sin_played(card: Card) -> void:
	if card == null:
		return
	for s in card.sins:
		sin_counts[s] = sin_counts.get(s, 0) + 1

func has_relic(id: StringName) -> bool:
	return id in relics

func has_virtue(id: StringName) -> bool:
	return id in virtues

func add_relic(id: StringName) -> void:
	if id == &"" or id in relics:
		return
	relics.append(id)
	match id:
		&"heart_of_cinder":
			max_hp += 10
			current_hp += 10
		&"crimson_vessel":
			max_hp += 15
			current_hp = max_hp
		&"merchants_ring":
			souls += 35
		&"velvet_pouch":
			max_hp += 5
			current_hp += 5
			souls += 20
		&"midas_finger":
			souls += 45
		&"ash_crown":
			max_hp += 12
			current_hp += 12

func shift_corruption(delta: int) -> void:
	corruption = clampi(corruption + delta, -12, 16)

func get_moral_state() -> Dictionary:
	if corruption <= -2 or virtues.size() >= 3:
		return {
			"id": "pure",
			"label": "Pure",
			"color": Color(0.48, 0.90, 0.96),
			"tooltip": "Pure: Your restraint and Virtues have kept your soul unstained.",
		}
	if corruption >= 5:
		return {
			"id": "corrupted",
			"label": "Corrupted",
			"color": Color(0.95, 0.30, 0.30),
			"tooltip": "Corrupted: Dark bargains and forbidden power weigh heavily on your soul.",
		}
	return {
		"id": "balance",
		"label": "On the Balance",
		"color": Color(0.96, 0.84, 0.44),
		"tooltip": "On the Balance: Neither wholly pure nor wholly damned—your choices still tip the scales.",
	}

func get_moral_label() -> String:
	return str(get_moral_state().get("label", "On the Balance"))

func can_enter_secret_act() -> bool:
	return str(get_moral_state().get("id", "balance")) == "pure"

func add_virtue(id: StringName) -> void:
	if id == &"" or id in virtues:
		return
	virtues.append(id)
	shift_corruption(-2)

func add_card_to_deck(card: Card) -> void:
	if card == null:
		return
	var is_pride_card: bool = Card.Sin.PRIDE in card.sins
	if not is_pride_card and has_relic(&"mammon_statue") and (Card.Sin.GREED in card.sins):
		is_pride_card = true
	if not is_pride_card:
		for existing in deck:
			if existing != null and existing.pride_purist and not existing.tainted:
				existing.tainted = true
				existing.weight += 3
				existing.exhaust = true
	deck.append(card)

func mark_level_cleared(level: Level) -> void:
	if level == null:
		return
	var reward := level.reward_souls
	if has_relic(&"usurers_ledger"):
		reward = int(round(float(reward) * 1.25))
	if has_relic(&"bone_dice"):
		reward += 15
	if has_relic(&"midas_finger"):
		reward += 10
	if has_relic(&"cursed_coin"):
		reward = int(round(float(reward) * 0.85))
	if has_virtue(&"virtue_charity"):
		reward = int(round(float(reward) * 0.70))
	souls += maxi(0, reward)
	if has_relic(&"soul_lantern"):
		current_hp = mini(max_hp, current_hp + 5)
	if active_node_name == "act_finale":
		var key := "Act%d" % level.act_number
		if not cleared_nodes.has(key):
			cleared_nodes.append(key)
		map_cleared_ids.clear()
		map_current_id = ""
		act_map_nodes.clear()
		act_map_act = -1
		if level.act_number >= 4 or (level.act_number == 3 and not can_enter_secret_act()):
			run_won = true
		else:
			current_act = maxi(current_act, level.act_number + 1)
	else:
		if active_node_name != "" and not map_cleared_ids.has(active_node_name):
			map_cleared_ids.append(active_node_name)
			map_current_id = active_node_name

func apply_demon_pact(level: Level) -> String:
	if level == null:
		return ""
	corruption += 1
	match level.sin_type:
		Card.Sin.LUST:
			var choices := CardLibrary.pick_draft_choices(1, Card.Sin.LUST)
			if choices.size() > 0:
				add_card_to_deck(choices[0])
				return "Lilith grants '%s'." % choices[0].name
		Card.Sin.GLUTTONY:
			bonus_strength += 1
			max_hp = max(20, max_hp - 5)
			current_hp = min(current_hp, max_hp)
			return "Glutus grants +1 Strength (-5 Max HP)."
		Card.Sin.WRATH:
			corruption += 1
			bonus_strength += 2
			current_hp = max(1, current_hp - 8)
			return "Incendio grants +2 Strength (-8 HP)."
		Card.Sin.ENVY:
			souls += 15
			var choices := CardLibrary.pick_draft_choices(1, Card.Sin.ENVY)
			if choices.size() > 0:
				add_card_to_deck(choices[0])
				return "Malifis grants '%s' & 15 Souls." % choices[0].name
		Card.Sin.GREED:
			souls += 60
			current_hp = min(max_hp, current_hp + 10)
			return "Midas grants 60 Souls & +10 HP."
		Card.Sin.SLOTH:
			current_hp = max_hp
			return "Torporus restores you to full HP."
		Card.Sin.PRIDE:
			corruption += 2
			bonus_strength += 2
			return "Hubris crowns you (+2 Strength)."
	return ""
