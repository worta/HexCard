extends Node

const DeckPileWidget := preload("res://main_game/gui_elements/deck_pile_widget.gd")

# Automated headless multiplayer simulation & state verification suite.
# Run with:
#   Godot_v4.6.1-stable_win64_console.exe --headless --path . res://tests/test_multiplayer_sim.tscn
# Exits 0 if every assertion passes, 1 if any assertion fails.

var _passed: int = 0
var _failed: int = 0
var _verbose: bool = false
var _suite_timings: Array[Dictionary] = []

func _ready() -> void:
	_verbose = "--verbose" in OS.get_cmdline_user_args()
	var t_total_start := Time.get_ticks_msec()
	print("=== HexCard Comprehensive Test Suite ===")
	_run_suite("character_roster_and_sprites", _test_character_roster_and_sprites)
	_run_suite("apostate_multi_peer_isolation", _test_apostate_multi_peer_isolation)
	_run_suite("stolen_enemy_cards_in_card_library", _test_stolen_enemy_cards_in_card_library)
	_run_suite("multiplayer_only_cards_filtering", _test_multiplayer_only_cards_filtering)
	_run_suite("venial_sin_draft_filtering", _test_venial_sin_draft_filtering)
	_run_suite("peer_hp_sync_storage", _test_peer_hp_sync_storage)
	_run_suite("encounter_pool_integrity", _test_encounter_pool_integrity)
	_run_suite("shackled_prisoner_exhaust_and_unleash", _test_shackled_prisoner_exhaust_and_unleash)
	_run_suite("boss_scaling_flags", _test_boss_scaling_flags)
	_run_suite("steal_and_add_card_local_caster_guard", _test_steal_and_add_card_local_caster_guard)
	_run_suite("hex_neighbors_and_enemy_summon", _test_hex_neighbors_and_enemy_summon)
	_run_suite("carved_map_connectivity", _test_carved_map_connectivity)
	_run_suite("cracking_hex_crumble_rules", _test_cracking_hex_crumble_rules)
	_run_suite("boss_aoe_and_lifesteal", _test_boss_aoe_and_lifesteal)
	_run_suite("github_updater_semver", _test_github_updater_semver)
	_run_suite("tainted_pride_alt_disabled", _test_tainted_pride_alt_disabled)
	_run_suite("three_energy_sin_cards", _test_three_energy_sin_cards)
	_run_suite("dominant_sin_and_active_turn_highlight", _test_dominant_sin_and_active_turn_highlight)
	_run_suite("turn_order_tutorial_math", _test_turn_order_tutorial_math)
	_run_suite("enemy_card_range_description", _test_enemy_card_range_description)
	_run_suite("deck_sin_scaling_cards", _test_deck_sin_scaling_cards)
	_run_suite("enemy_ai_pathing_modes", _test_enemy_ai_pathing_modes)
	_run_suite("wrath_low_hp_cards", _test_wrath_low_hp_cards)
	_run_suite("boss_repeat_fight_snapshot", _test_boss_repeat_fight_snapshot)
	_run_suite("ally_shield_survives_turn_start", _test_ally_shield_survives_turn_start)
	_run_suite("enemy_range_preview_preserves_move_highlights", _test_enemy_range_preview_preserves_move_highlights)
	_run_suite("deck_pile_widget_and_turn_order", _test_deck_pile_widget_and_turn_order)
	_run_suite("thorns_decay_on_hp_damage", _test_thorns_decay_on_hp_damage)
	_run_suite("moral_meter_and_virtue_anti_corruption", _test_moral_meter_and_virtue_anti_corruption)
	_run_suite("pull_across_abyss_and_relic_tweaks", _test_pull_across_abyss_and_relic_tweaks)
	_run_suite("enemy_virtue_strength_and_bonus_range", _test_enemy_virtue_strength_and_bonus_range)
	await _run_suite_async("playstyle_relics_and_gamescene_e2e", _test_playstyle_warping_relics)
	_run_suite("all_cards_relics_and_events_integrity", _test_all_cards_relics_and_events_integrity)
	_run_suite("combat_status_edge_cases", _test_combat_status_edge_cases)
	_run_suite("save_manager_roundtrip", _test_save_manager_roundtrip)
	var total_ms := Time.get_ticks_msec() - t_total_start
	_suite_timings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["ms"]) > int(b["ms"]))
	var top_parts: Array[String] = []
	for i in range(mini(5, _suite_timings.size())):
		top_parts.append("%s=%dms" % [_suite_timings[i]["name"], int(_suite_timings[i]["ms"])])
	print("Slowest suites: %s" % ", ".join(top_parts))
	print("=== Result: %d passed, %d failed in %d ms ===" % [_passed, _failed, total_ms])
	get_tree().quit(0 if _failed == 0 else 1)

func _run_suite(suite_name: String, fn: Callable) -> void:
	var p0 := _passed
	var f0 := _failed
	var t0 := Time.get_ticks_msec()
	fn.call()
	var dt := Time.get_ticks_msec() - t0
	_suite_timings.append({"name": suite_name, "ms": dt})
	var dp := _passed - p0
	var df := _failed - f0
	print("  [%s] %-46s %3d asserts (%d ms)" % ["PASS" if df == 0 else "FAIL", suite_name, dp + df, dt])

func _run_suite_async(suite_name: String, fn: Callable) -> void:
	var p0 := _passed
	var f0 := _failed
	var t0 := Time.get_ticks_msec()
	await fn.call()
	var dt := Time.get_ticks_msec() - t0
	_suite_timings.append({"name": suite_name, "ms": dt})
	var dp := _passed - p0
	var df := _failed - f0
	print("  [%s] %-46s %3d asserts (%d ms)" % ["PASS" if df == 0 else "FAIL", suite_name, dp + df, dt])

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		if _verbose:
			print("    [PASS] %s" % msg)
	else:
		_failed += 1
		printerr("    [FAIL] %s" % msg)

func _test_character_roster_and_sprites() -> void:
	var classes := ["Velvet Dancer", "Hollow Maw", "Cinder Zealot", "Mirror Thief", "Gilded Broker", "Iron Sleeper", "Fallen Sovereign", "Apostate"]
	var expected_sizes := {"Apostate": 8}
	for cls in classes:
		var deck := CardLibrary.create_starter_deck(cls)
		var want := int(expected_sizes.get(cls, 10))
		_assert(deck.size() == want, "Starter deck size for %s == %d (got %d)" % [cls, want, deck.size()])
		var has_null := false
		for c in deck:
			if c == null:
				has_null = true
		_assert(not has_null, "Starter deck for %s has no null cards" % cls)
	var strike := CardLibrary.create_strike()
	_assert(strike.sins.is_empty(), "Strike is neutral (no sin)")
	var run_card := CardLibrary.create_walk()
	_assert(run_card.name == "Run", "Walk renamed to Run")

func _test_apostate_multi_peer_isolation() -> void:
	NetworkManager.is_multiplayer = true
	NetworkManager.peer_apostate_cards.clear()
	var specs_a: Array[Dictionary] = [{"type": "damage", "val": 7, "range": 2, "pts": 3, "step": 2}]
	var specs_b: Array[Dictionary] = [{"type": "shield", "val": 10, "range": 0, "pts": 2, "step": 3}]
	NetworkManager.rpc_sync_apostate_card(1, "Grimoire A", specs_a)
	NetworkManager.rpc_sync_apostate_card(2, "Grimoire B", specs_b)
	_assert(NetworkManager.peer_apostate_cards[1]["name"] == "Grimoire A", "Peer 1 Apostate card preserved")
	_assert(NetworkManager.peer_apostate_cards[2]["name"] == "Grimoire B", "Peer 2 Apostate card preserved")
	var built_a := ApostateForge.build_card(specs_a, "Grimoire A")
	var built_b := ApostateForge.build_card(specs_b, "Grimoire B")
	_assert(built_a.weight <= 3 and built_b.weight <= 3, "Apostate crafted card weight stays <= 3")
	_assert(built_a.get_effective_id() == ApostateForge.CARD_ID and built_b.get_effective_id() == ApostateForge.CARD_ID, "Both use apostate_grimoire ID")
	NetworkManager.peer_apostate_cards.clear()

func _test_stolen_enemy_cards_in_card_library() -> void:
	var ids := [&"e_quick_scratch", &"e_feast_1", &"b_tor_mire", &"e_mimic_steal_1", &"e_prisoner_lunge"]
	for cid in ids:
		var c := CardLibrary.get_card_by_id(cid)
		_assert(c != null, "CardLibrary.get_card_by_id resolves stolen enemy card %s" % String(cid))
	var draft_ids: Dictionary = {}
	for c in CardLibrary.create_all_draftable_cards():
		draft_ids[c.get_effective_id()] = true
	for cid in ids:
		_assert(not draft_ids.has(cid), "Enemy card %s is excluded from draftable pool" % String(cid))

func _test_multiplayer_only_cards_filtering() -> void:
	var mp_count := 0
	for c in CardLibrary.create_all_draftable_cards():
		if "Multiplayer" in c.tags:
			mp_count += 1
	_assert(mp_count == 20, "Exactly 20 Multiplayer-tagged cards exist (got %d)" % mp_count)
	NetworkManager.is_multiplayer = false
	for _i in range(4):
		for c in CardLibrary.pick_draft_choices(3, -1, 2):
			_assert(not ("Multiplayer" in c.tags), "SP draft never contains Multiplayer card (%s)" % c.name)
	NetworkManager.is_multiplayer = true

func _test_venial_sin_draft_filtering() -> void:
	NetworkManager.is_multiplayer = false
	var allowed: Array[int] = [Card.Sin.WRATH, Card.Sin.ENVY]
	for _i in range(4):
		for c in CardLibrary.pick_draft_choices(3, Card.Sin.WRATH, 2, false, allowed):
			var ok := c.sins.is_empty() or (Card.Sin.WRATH in c.sins) or (Card.Sin.ENVY in c.sins)
			_assert(ok, "Draft card '%s' respects allowed sins (Wrath/Envy)" % c.name)
	GameStateNode.reset_run("Apostate", -1)
	_assert(GameStateNode.get_allowed_draft_sins().is_empty(), "Apostate has unrestricted draft sins")

func _test_peer_hp_sync_storage() -> void:
	NetworkManager.is_multiplayer = true
	NetworkManager.peer_run_hp.clear()
	NetworkManager.rpc_sync_player_hp(1, 27, 50, 2)
	NetworkManager.rpc_sync_player_hp(2, 12, 38, 0)
	_assert(int(NetworkManager.peer_run_hp[1]["hp"]) == 27 and int(NetworkManager.peer_run_hp[1]["max_hp"]) == 50, "Peer 1 HP synced (27/50)")
	_assert(int(NetworkManager.peer_run_hp[2]["hp"]) == 12 and int(NetworkManager.peer_run_hp[2]["max_hp"]) == 38, "Peer 2 HP synced (12/38)")
	NetworkManager.peer_run_hp.clear()

func _test_encounter_pool_integrity() -> void:
	var templates := EnemyEncounters.get_encounter_templates()
	_assert(templates.size() >= 28, "At least 28 normal encounters exist (got %d)" % templates.size())
	var seen_ids: Dictionary = {}
	for t in templates:
		var id_s := str(t["id"])
		_assert(not seen_ids.has(id_s), "Unique encounter ID: %s" % id_s)
		seen_ids[id_s] = true
		var built: Array = t["build"].call(1.0)
		_assert(built.size() >= 1, "Encounter %s spawns >= 1 unit" % id_s)
		for cfg in built:
			var pos: Vector2i = cfg.get("pos", Vector2i.ZERO)
			var d := (absi(pos.x) + absi(pos.y) + absi(pos.x + pos.y)) / 2
			_assert(d <= 3, "Encounter %s unit %s within board_radius=3 (%s, dist=%d)" % [id_s, str(cfg.get("name", "?")), str(pos), d])

func _test_shackled_prisoner_exhaust_and_unleash() -> void:
	var cfg := EnemyEncounters.create_standard_prisoner(Vector2i.ZERO, 1.0)
	var u := Unit.new()
	u.setup_from_config(cfg, null)
	_assert(u.has_shackles() and u.count_shackles() == 3, "Shackled Prisoner starts with 3 shackles")
	# Simulate exhausting all 3 shackles
	for pile in [u.enemy_hand, u.enemy_draw_pile, u.enemy_discard_pile]:
		for i in range(pile.size() - 1, -1, -1):
			var c: Card = pile[i]
			if c != null and c.get_effective_id() == &"e_shackle_break":
				pile.remove_at(i)
	_assert(not u.has_shackles(), "Shackled Prisoner has 0 shackles after breaking all 3")
	u.free()

func _test_boss_scaling_flags() -> void:
	var wrath_bosses := EnemyEncounters.get_bosses_for_sin(Card.Sin.WRATH)
	var incendio := wrath_bosses[0]
	var cindermaw := wrath_bosses[1]
	_assert(int(incendio.get("ignite_hex_every", 0)) == 1, "Incendio ignites 1 hex every turn")
	_assert(int(cindermaw.get("scale_str_on_hit_taken", 0)) == 1, "Cindermaw enrages on hit taken")
	var lust_bosses := EnemyEncounters.get_bosses_for_sin(Card.Sin.LUST)
	_assert(bool(lust_bosses[1].get("enrage_on_obsession", false)), "Asmodeus enrages on unplayed Obsession")

func _test_steal_and_add_card_local_caster_guard() -> void:
	var src_steal := FileAccess.get_file_as_string("res://main_game/cards/effects/StealCardEffect.gd")
	var src_add := FileAccess.get_file_as_string("res://main_game/cards/effects/AddCardEffect.gd")
	_assert("is_local_caster()" in src_steal, "StealCardEffect checks is_local_caster()")
	_assert("is_local_caster()" in src_add, "AddCardEffect checks is_local_caster()")

func _test_hex_neighbors_and_enemy_summon() -> void:
	var hf := HexField.new()
	hf.generate_board(3)
	var center_n := hf.get_neighbors(Vector2i.ZERO)
	_assert(center_n.size() == 6, "HexField.get_neighbors(0,0) returns 6 neighbors (got %d)" % center_n.size())
	var edge_n := hf.get_neighbors(Vector2i(3, 0))
	_assert(edge_n.size() == 3, "HexField.get_neighbors(3,0) returns 3 in-bounds neighbors (got %d)" % edge_n.size())
	hf.free()

func _test_carved_map_connectivity() -> void:
	var coop_spawns: Array[Vector2i] = [Vector2i(-2, 0), Vector2i(-2, 1), Vector2i(-3, 1), Vector2i(-3, 0)]
	for t in EnemyEncounters.get_encounter_templates():
		if not t.has("map_layout"):
			continue
		var layout: Dictionary = t["map_layout"]
		var removed: Array = layout.get("removed_cells", [])
		if removed.is_empty():
			continue
		var id_s := str(t["id"])
		var built: Array = t["build"].call(1.0)
		var reserved: Array[Vector2i] = coop_spawns.duplicate()
		for cfg in built:
			reserved.append(cfg.get("pos", Vector2i.ZERO))
		var sizes := {}
		for p_cnt in [1, 4]:
			var hf := HexField.new()
			hf.generate_board(3)
			hf.apply_map_layout(layout, reserved, p_cnt)
			sizes[p_cnt] = hf.cells.size()
			var visited: Dictionary = {Vector2i(-2, 0): true}
			var q: Array[Vector2i] = [Vector2i(-2, 0)]
			while q.size() > 0:
				var cur: Vector2i = q.pop_front()
				for n in hf.get_neighbors(cur):
					if not visited.has(n) and not hf.is_blocking_object(n):
						visited[n] = true
						q.append(n)
			for sp in coop_spawns:
				_assert(hf.has_cell(sp) and visited.has(sp), "Carved map %s (%dp) keeps & connects co-op spawn %s" % [id_s, p_cnt, str(sp)])
			for cfg in built:
				var ep: Vector2i = cfg.get("pos", Vector2i.ZERO)
				_assert(hf.has_cell(ep) and visited.has(ep), "Carved map %s (%dp) keeps & connects enemy %s at %s" % [id_s, p_cnt, str(cfg.get("name", "?")), str(ep)])
			hf.free()
		_assert(int(sizes[4]) >= int(sizes[1]), "Carved map %s 4p size (%d) >= 1p size (%d)" % [id_s, int(sizes[4]), int(sizes[1])])

func _test_cracking_hex_crumble_rules() -> void:
	var hf := HexField.new()
	hf.generate_board(3)
	var dummy := Node2D.new()
	hf.register_unit(dummy, Vector2i(3, 0))
	var first_pick := hf.pick_next_cracking_cell(14)
	_assert(first_pick.x != 999, "pick_next_cracking_cell finds a valid outer-edge hex")
	_assert(first_pick != Vector2i(3, 0), "pick_next_cracking_cell never picks an occupied hex")
	_assert(hf.hex_distance(Vector2i.ZERO, first_pick) == 3, "pick_next_cracking_cell prefers outer edge (dist=3)")
	hf.add_cracking_cell(first_pick)
	var collapsed := hf.collapse_cracking_cells()
	_assert(collapsed.size() == 1 and not hf.has_cell(first_pick), "collapse_cracking_cells removes cracked hex")
	# Simulate 30 turns of crumbling and verify floor (>= 14 cells) and connectivity hold
	for _t in range(30):
		var nc := hf.pick_next_cracking_cell(14)
		if nc.x != 999:
			hf.add_cracking_cell(nc)
			hf.collapse_cracking_cells()
	_assert(hf.cells.size() >= 14, "Arena crumble respects min_cells=14 floor (got %d)" % hf.cells.size())
	_assert(hf.has_cell(Vector2i(3, 0)), "Occupied hex (3,0) is never removed")
	dummy.free()
	hf.free()

func _test_boss_aoe_and_lifesteal() -> void:
	var hf := HexField.new()
	hf.generate_board(3)
	var tt_adj := TargetType.make_enemy(1, TargetType.AreaType.ALL_IN_RANGE, 1)
	var adj_cells := tt_adj.get_affected_cells(Vector2i.ZERO, Vector2i(1, 0), hf)
	_assert(adj_cells.size() == 6, "ALL_IN_RANGE(1) from center hits all 6 adjacent hexes (got %d)" % adj_cells.size())
	var tt_glob := TargetType.make_enemy(7, TargetType.AreaType.ALL_IN_RANGE, 7)
	var glob_cells := tt_glob.get_affected_cells(Vector2i.ZERO, Vector2i(1, 0), hf)
	_assert(glob_cells.size() == 36, "ALL_IN_RANGE(7) from center hits all 36 other hexes (got %d)" % glob_cells.size())
	var ls_dmg := Fx.lifesteal_damage(10, 1, 50)
	_assert(ls_dmg.lifesteal_percent == 50 and "Lifesteal 50%" in ls_dmg.get_description(), "Lifesteal DamageEffect sets percent and description")
	for s in [Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH, Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE]:
		for b in EnemyEncounters.get_bosses_for_sin(s):
			var aoe_cnt := 0
			for c in b.get("deck_cards", []):
				for eff in c.effects:
					if eff != null and eff.target_type != null and eff.target_type.area_type != TargetType.AreaType.SINGLE:
						aoe_cnt += 1
						break
			_assert(aoe_cnt >= 1, "Boss '%s' has >= 1 AoE/global card (got %d)" % [str(b.get("name", "?")), aoe_cnt])
	hf.free()

func _test_github_updater_semver() -> void:
	_assert(UpdateManager.is_newer_version("v0.2.0", "0.1.0"), "Updater detects v0.2.0 > 0.1.0")
	_assert(UpdateManager.is_newer_version("0.1.1", "0.1.0"), "Updater detects 0.1.1 > 0.1.0")
	_assert(not UpdateManager.is_newer_version("v0.1.0", "0.1.0"), "Updater ignores equal version v0.1.0 == 0.1.0")
	_assert(not UpdateManager.is_newer_version("v0.0.9", "0.1.0"), "Updater ignores older version v0.0.9 < 0.1.0")
	var info := UpdateManager.parse_release_payload({
		"tag_name": "v0.2.0",
		"name": "v0.2.0",
		"body": "Notes",
		"html_url": "https://github.com/worta/HexCard/releases/tag/v0.2.0",
		"assets": [{"name": "HexCard.zip", "browser_download_url": "https://example.com/HexCard.zip", "size": 12345}],
	}, "0.1.0")
	_assert(bool(info.get("is_newer", false)) and str(info.get("download_url", "")) == "https://example.com/HexCard.zip", "Updater parses GitHub release asset payload")

func _test_tainted_pride_alt_disabled() -> void:
	var c := CardLibrary.get_card_by_id(&"immaculate_blade")
	_assert(c != null and c.has_alt_choice(), "Untainted Immaculate Blade has Step (2) alt choice")
	c.tainted = true
	_assert(not c.has_alt_choice(), "Tainted Immaculate Blade hides alt choice")
	_assert(c.get_highlight_kind_for_mode(false) == &"self", "Tainted Immaculate Blade targets self to exhaust")

func _test_three_energy_sin_cards() -> void:
	var expected := {
		Card.Sin.LUST: &"rapture_in_motion",
		Card.Sin.GLUTTONY: &"world_eaters_maw",
		Card.Sin.WRATH: &"cataclysm_of_ash",
		Card.Sin.ENVY: &"shattered_pantheon",
		Card.Sin.GREED: &"imperial_ransom",
		Card.Sin.SLOTH: &"eon_of_stone",
		Card.Sin.PRIDE: &"coronation_of_one",
	}
	for s in expected.keys():
		var card := CardLibrary.get_card_by_id(expected[s])
		_assert(card != null and card.cost == 3 and (s in card.sins), "3-energy Sin card '%s' exists for sin %d" % [str(expected[s]), int(s)])
	var lust_3 := CardLibrary.get_card_by_id(&"rapture_in_motion")
	_assert(lust_3 != null and lust_3.weight == -1, "Rapture in Motion (Lust 3-cost) has weight -1")

func _test_dominant_sin_and_active_turn_highlight() -> void:
	var old_deck := GameStateNode.deck.duplicate()
	var old_counts := GameStateNode.sin_counts.duplicate()
	GameStateNode.sin_counts.clear()
	GameStateNode.deck = [
		CardLibrary.get_card_by_id(&"strike"),
		CardLibrary.get_card_by_id(&"strike"),
		CardLibrary.get_card_by_id(&"strike"),
		CardLibrary.get_card_by_id(&"strike"),
		CardLibrary.get_card_by_id(&"gilded_knuckles"),
		CardLibrary.get_card_by_id(&"bribe_the_scales"),
		CardLibrary.get_card_by_id(&"cinder_slash"),
	]
	_assert(GameStateNode.get_dominant_sin_name() == "Greed", "Dominant sin is Greed when Greed outnumbers other sins (even with more Neutral cards)")
	GameStateNode.deck = old_deck
	GameStateNode.sin_counts = old_counts

	var hf := HexField.new()
	hf.generate_board(2)
	var u := Unit.new()
	u.board = hf
	u.board_pos = Vector2i.ZERO
	u.is_active_turn = true
	hf.set_active_turn_cells(u.get_footprint_cells())
	_assert(hf.active_turn_cells.has(Vector2i.ZERO), "Active turn cell highlights unit starting hex")
	u.move_to_cell(Vector2i(1, 0))
	_assert(hf.active_turn_cells.has(Vector2i(1, 0)) and not hf.active_turn_cells.has(Vector2i.ZERO), "Moving active unit updates active_turn_cells")
	u.free()
	hf.free()

func _test_turn_order_tutorial_math() -> void:
	# Playing both Weight-4 cards + 1 Weight-1 card leaves 2x Weight-1 + 3x Weight-0 = Hand Weight 2 -> 4 + 2 = 6 < 8
	var heavy1 := CardLibrary.make_card("Leaden Smash", 1, [Card.Sin.WRATH], [Fx.damage(7, 1)], "", "Common", &"tut_leaden_smash", 4)
	var heavy2 := CardLibrary.make_card("Iron Cleave", 1, [Card.Sin.WRATH], [Fx.damage(7, 1)], "", "Common", &"tut_iron_cleave", 4)
	var light1 := CardLibrary.make_card("Quick Jab", 1, [Card.Sin.WRATH], [Fx.damage(5, 1)], "", "Common", &"tut_quick_jab", 1)
	var run_c := CardLibrary.create_walk()
	var feather := CardLibrary.make_card("Feather Slash", 1, [Card.Sin.LUST], [Fx.damage(6, 1)], "", "Common", &"tut_feather_slash", 0)
	var base_w := 4
	var enemy_turn := 8
	var optimal_turn := base_w + (light1.weight + run_c.weight + feather.weight * 3)
	var kept_heavy_turn := base_w + (heavy2.weight + run_c.weight + feather.weight * 3)
	_assert(optimal_turn < enemy_turn, "Playing both Weight-4 cards yields Turn Order %d < %d" % [optimal_turn, enemy_turn])
	_assert(kept_heavy_turn > enemy_turn, "Keeping one Weight-4 card yields Turn Order %d > %d (lethal)" % [kept_heavy_turn, enemy_turn])
	_assert(heavy1.weight == 4 and feather.weight == 0, "Tutorial card weights match puzzle design")

func _test_enemy_card_range_description() -> void:
	var scratch := EnemyEncounters.find_enemy_card_by_id(&"e_quick_scratch")
	_assert(scratch != null and "Range 1." in scratch.get_description(), "Move+Attack enemy card 'Quick Scratch' includes 'Range 1.' in description")
	var spark := EnemyEncounters.find_enemy_card_by_id(&"e_spark_drift")
	_assert(spark != null and "Range 4." in spark.get_description(), "Move+Burn enemy card 'Spark Drift' includes 'Range 4.' in description")
	var badges := CombatEnemyAI.get_card_intent_badges(spark)
	var has_rng4 := false
	for b in badges:
		if str(b.get("text", "")) == "RNG 4":
			has_rng4 = true
	_assert(has_rng4, "Intent badges for 'Spark Drift' include 'RNG 4'")

func _test_deck_sin_scaling_cards() -> void:
	var same_ids: Array[StringName] = [
		&"velvet_devotion", &"endless_appetite", &"crimson_crescendo",
		&"covetous_edge", &"compound_interest", &"monolith_vow", &"sovereign_legion",
	]
	for cid in same_ids:
		var c := CardLibrary.get_card_by_id(cid)
		_assert(c != null, "Same-Sin scaling card '%s' exists" % String(cid))
	var cross_pairs := {
		&"gilded_temptation": [Card.Sin.LUST, Card.Sin.GREED],
		&"bloodfire_feast": [Card.Sin.WRATH, Card.Sin.GLUTTONY],
		&"crownbreaker": [Card.Sin.ENVY, Card.Sin.PRIDE],
		&"vault_of_ages": [Card.Sin.GREED, Card.Sin.SLOTH],
		&"hibernating_maw": [Card.Sin.SLOTH, Card.Sin.GLUTTONY],
		&"imperious_fury": [Card.Sin.PRIDE, Card.Sin.WRATH],
	}
	for cid in cross_pairs.keys():
		var c := CardLibrary.get_card_by_id(cid)
		var pair: Array = cross_pairs[cid]
		_assert(c != null and (pair[0] in c.sins), "Cross-Sin scaling card '%s' belongs to Sin %d" % [String(cid), int(pair[0])])
		_assert(c != null and c.effects.size() > 0 and int(c.effects[0].get("deck_sin_type")) == int(pair[1]), "Cross-Sin scaling card '%s' scales with Sin %d" % [String(cid), int(pair[1])])

	var old_deck := GameStateNode.deck.duplicate()
	GameStateNode.deck = [
		CardLibrary.get_card_by_id(&"crimson_crescendo"),
		CardLibrary.get_card_by_id(&"cinder_cone"),
		CardLibrary.get_card_by_id(&"hellfire_barrage"),
	]
	_assert(GameStateNode.count_sin_in_deck(Card.Sin.WRATH) == 3, "count_sin_in_deck counts 3 Wrath cards")
	_assert(Effect.get_deck_sin_bonus(Card.Sin.WRATH, 1) == 3, "Deck-Sin bonus returns +3 for 3 Wrath cards")
	GameStateNode.deck = old_deck

func _test_enemy_ai_pathing_modes() -> void:
	var hf := HexField.new()
	hf.generate_board(2)
	# Bridge-like layout: remove all cells except (-2,0), (-1,0), (0,0), (1,0), (2,0)
	for c in hf.cells.keys():
		if c.y != 0:
			hf.cells.erase(c)
	# Place EMBER_PIT at (0,0) on the single corridor from (-2,0) to (2,0)
	hf.tile_objects[Vector2i(0, 0)] = HexField.TileObject.EMBER_PIT

	var u := Unit.new()
	u.board = hf
	u.board_pos = Vector2i(-2, 0)

	# CAREFUL never crosses EMBER_PIT even if it's the only path
	u.ai_pathing = Unit.AIPathing.CAREFUL
	var step_careful := CombatEnemyAI.find_best_step_toward(Vector2i(-1, 0), Vector2i(2, 0), hf, u)
	_assert(step_careful == Vector2i(-1, 0), "CAREFUL refuses to step onto EMBER_PIT")

	# NORMAL crosses EMBER_PIT when no safe path exists to attack
	u.ai_pathing = Unit.AIPathing.NORMAL
	var step_normal_forced := CombatEnemyAI.find_best_step_toward(Vector2i(-1, 0), Vector2i(2, 0), hf, u)
	_assert(step_normal_forced == Vector2i(0, 0), "NORMAL crosses EMBER_PIT when it is the only path to reach target")

	# NORMAL still NEVER crosses ABYSS_PIT (instant death)
	hf.tile_objects[Vector2i(0, 0)] = HexField.TileObject.ABYSS_PIT
	var step_normal_abyss := CombatEnemyAI.find_best_step_toward(Vector2i(-1, 0), Vector2i(2, 0), hf, u)
	_assert(step_normal_abyss == Vector2i(-1, 0), "NORMAL always avoids ABYSS_PIT instant-death tile")

	# MAD charges straight over ABYSS_PIT
	u.ai_pathing = Unit.AIPathing.MAD
	var step_mad := CombatEnemyAI.find_best_step_toward(Vector2i(-1, 0), Vector2i(2, 0), hf, u)
	_assert(step_mad == Vector2i(0, 0), "MAD takes shortest path regardless of hazards")

	# Verify NORMAL takes a safe detour around EMBER_PIT when one exists
	hf.cells[Vector2i(-1, 1)] = true
	hf.cells[Vector2i(0, 1)] = true
	hf.cells[Vector2i(1, 1)] = true
	hf.tile_objects[Vector2i(0, 0)] = HexField.TileObject.EMBER_PIT
	u.ai_pathing = Unit.AIPathing.NORMAL
	var step_detour := CombatEnemyAI.find_best_step_toward(Vector2i(-1, 0), Vector2i(2, 0), hf, u)
	_assert(step_detour != Vector2i(0, 0) and step_detour != Vector2i(-1, 0), "NORMAL detours around EMBER_PIT when a safe path exists")

	u.free()
	hf.free()

func _test_wrath_low_hp_cards() -> void:
	var ids: Array[StringName] = [&"scarred_fury", &"last_ember", &"bloodletting_roar", &"deathwish_charge", &"martyrs_pyre"]
	for cid in ids:
		var c := CardLibrary.get_card_by_id(cid)
		_assert(c != null and (Card.Sin.WRATH in c.sins), "Wrath low-HP card '%s' exists" % String(cid))
	var ember := CardLibrary.get_card_by_id(&"last_ember")
	_assert(ember != null and "missing HP" in ember.get_description(), "Last Ember describes missing HP scaling")

func _test_boss_repeat_fight_snapshot() -> void:
	GameStateNode.reset_run("Cinder Zealot")
	GameStateNode.current_hp = 37
	GameStateNode.souls = 88
	GameStateNode.corruption = 2
	GameStateNode.capture_boss_start_snapshot()
	GameStateNode.current_hp = 0
	GameStateNode.souls = 12
	GameStateNode.corruption = 7
	GameStateNode.boss_retry_used = true
	_assert(GameStateNode.restore_boss_start_snapshot(), "Boss start snapshot restores successfully")
	_assert(GameStateNode.current_hp == 37 and GameStateNode.souls == 88 and GameStateNode.corruption == 2, "Boss retry restores exact HP, Souls, and Corruption")
	_assert(GameStateNode.boss_retry_used, "boss_retry_used remains true so only 1 repeat is allowed")
	GameStateNode.clear_boss_retry()
	_assert(not GameStateNode.boss_retry_used and GameStateNode.boss_start_snapshot.is_empty(), "clear_boss_retry resets retry state")

func _test_ally_shield_survives_turn_start() -> void:
	var u := Unit.new()
	u.add_shield(4, false) # own shield
	u.add_shield(7, true)  # ally-granted shield (e.g. Choir Acolyte)
	_assert(u.shield == 11, "Unit has 4 own + 7 ally shield = 11")
	u.reset_shield()
	_assert(u.shield == 7, "On unit's own turn start, 7 ally-granted shield is preserved while 4 own shield expires")
	u.reset_shield()
	_assert(u.shield == 0, "Ally-granted shield expires on the following turn start")
	u.free()

func _test_enemy_range_preview_preserves_move_highlights() -> void:
	var hf := HexField.new()
	hf.generate_board(2)
	hf.set_highlights([Vector2i(1, 0), Vector2i(0, 1)], [], [])
	hf.set_enemy_range_preview([Vector2i(1, 0), Vector2i(2, 0)])
	_assert(hf.highlighted_move.has(Vector2i(1, 0)), "Blue move highlights remain intact when previewing enemy range")
	_assert(hf.enemy_range_preview.has(Vector2i(1, 0)) and hf.enemy_range_preview.has(Vector2i(2, 0)), "Enemy range preview marks threat hexes simultaneously")
	hf.set_enemy_range_preview([])
	_assert(hf.highlighted_move.has(Vector2i(1, 0)) and hf.enemy_range_preview.is_empty(), "Clearing enemy range preview keeps move highlights intact")
	hf.free()

func _test_deck_pile_widget_and_turn_order() -> void:
	var dw := DeckPileWidget.new()
	dw.kind = DeckPileWidget.PileKind.DRAW
	dw.update_state(6, Color.RED, Color.GOLD, null, null, "Hand Wt: 5")
	_assert(dw.count == 6 and "Draw Pile: 6 cards" in dw.tooltip_text, "Draw Pile widget tracks count and hover tooltip")
	var disc := DeckPileWidget.new()
	disc.kind = DeckPileWidget.PileKind.DISCARD
	var c := CardLibrary.get_card_by_id(&"strike")
	disc.update_state(2, Color.RED, Color.GOLD, null, c)
	_assert(disc.count == 2 and disc.top_card == c and "Top: Strike" in disc.tooltip_text, "Discard Pile widget tracks top card and hover tooltip")
	dw.free()
	disc.free()

func _test_thorns_decay_on_hp_damage() -> void:
	var p := Player.new()
	p.is_player = true
	p.max_hp = 40
	p.hp = 40
	p.thorns = 6
	p.add_shield(5)
	p.take_damage(5) # fully blocked by Shield -> 0 HP damage -> Thorns stays 6
	_assert(p.thorns == 6, "Shield-blocked hit does not reduce player Thorns (got %d)" % p.thorns)
	p.take_damage(5) # 5 HP damage -> lose ceil(5/2) = 3 Thorns -> 3 left
	_assert(p.thorns == 3, "Taking 5 HP damage reduces Thorns by ceil(5/2)=3 (got %d)" % p.thorns)
	p.take_damage(10) # 10 HP damage -> lose 5 -> clamped at 0
	_assert(p.thorns == 0, "Thorns clamps cleanly at 0 (got %d)" % p.thorns)
	p.free()

func _test_moral_meter_and_virtue_anti_corruption() -> void:
	GameStateNode.reset_run("Cinder Zealot")
	_assert(GameStateNode.get_moral_label() == "On the Balance", "Fresh run starts On the Balance")
	GameStateNode.add_virtue(&"virtue_temperance")
	_assert(GameStateNode.corruption == -2 and GameStateNode.get_moral_label() == "Pure", "Taking a Virtue reduces Corruption to -2 (Pure)")
	GameStateNode.shift_corruption(7)
	_assert(GameStateNode.corruption == 5 and GameStateNode.get_moral_label() == "Corrupted", "Corruption +7 shifts Moral Meter to Corrupted")
	GameStateNode.reset_run("Cinder Zealot")

func _test_pull_across_abyss_and_relic_tweaks() -> void:
	var hf := HexField.new()
	hf.generate_board(2)
	hf.tile_objects[Vector2i(1, 0)] = HexField.TileObject.ABYSS_PIT
	var u := Unit.new()
	u.max_hp = 20
	u.hp = 20
	u.board = hf
	u.board_pos = Vector2i(2, 0)
	hf.register_unit(u, Vector2i(2, 0))
	hf.pull_unit(u, Vector2i(0, 0), 2)
	_assert(u.hp == 0 and u.board_pos == Vector2i(1, 0), "Pulling 2 hexes across ABYSS_PIT kills unit on step 1 instead of teleporting over pit")
	u.free()
	hf.free()

	var loom := RelicLibrary.get_relic_by_id(&"loom_of_fate")
	_assert(loom != null and "discard 1 chosen" in loom.description, "Loom of Fate uses targeted discard instead of devour")
	var zeal := RelicLibrary.get_relic_by_id(&"virtue_zeal")
	_assert(zeal != null and "+3 Burn" in zeal.description and "You start combat" in zeal.description, "Zeal grants player +3 Burn at combat start")

func _test_enemy_virtue_strength_and_bonus_range() -> void:
	var hf := HexField.new()
	hf.generate_board(3)
	var enemy := Unit.new()
	enemy.board = hf
	enemy.board_pos = Vector2i.ZERO
	enemy.bonus_range = 1
	enemy.strength = 2
	var imp_nip := EnemyEncounters.find_enemy_card_by_id(&"e_imp_nip")
	var info := CombatEnemyAI.inspect_enemy_card(enemy, imp_nip)
	_assert(int(info["range"]) == 2, "Vigilance bonus_range=+1 increases Range 1 enemy card to Range 2 (got %d)" % int(info["range"]))
	var target := Unit.new()
	target.is_player = true
	target.max_hp = 20
	target.hp = 20
	target.board = hf
	target.board_pos = Vector2i(2, 0)
	hf.register_unit(target, Vector2i(2, 0))
	var valid := imp_nip.get_valid_cells(enemy, hf)
	_assert(Vector2i(2, 0) in valid, "get_valid_cells respects Unit.bonus_range=+1")
	var ctx := EffectContext.new(enemy, hf, Vector2i(2, 0), null)
	ctx.target_unit = target
	imp_nip.effects[0].apply(ctx)
	_assert(target.hp == 11, "Humility strength=+2 increases 7-dmg enemy card to 9 dmg (HP 20 -> %d)" % target.hp)
	target.free()
	enemy.free()
	hf.free()

func _test_playstyle_warping_relics() -> void:
	GameStateNode.reset_run("Cinder Zealot", Card.Sin.WRATH)
	_assert(GameStateNode.get_allowed_draft_sins().size() > 0, "Normal run restricts draft sins")
	GameStateNode.add_relic(&"pact_third_sin")
	_assert(GameStateNode.get_allowed_draft_sins().is_empty(), "Pact of the Third Sin unlocks ALL sins in drafts")

	GameStateNode.add_relic(&"gravity_anchor")
	var hf := HexField.new()
	hf.generate_board(3)
	var e := Unit.new()
	e.is_player = false
	e.max_hp = 30
	e.hp = 30
	e.board = hf
	e.board_pos = Vector2i(1, 0)
	hf.register_unit(e, Vector2i(1, 0))
	hf.push_unit(e, Vector2i.ZERO, 1)
	_assert(e.hp == 26, "Gravity Anchor deals 4 slam damage on open-hex push (30 -> %d)" % e.hp)
	hf.tile_objects[Vector2i(1, 0)] = HexField.TileObject.CURSED_MIRE
	hf.pull_unit(e, Vector2i.ZERO, 1)
	_assert(e.hp == 18, "Gravity Anchor deals 8 slam damage when pulled onto a hazard (26 -> %d)" % e.hp)
	e.free()
	hf.free()

	var pend := RelicLibrary.get_relic_by_id(&"broken_pendulum")
	_assert(pend != null and pend.rarity == "Forbidden", "Chronos' Broken Pendulum exists as Forbidden relic")

	# Ally targeting + intent badge bonus_range
	var hf2 := HexField.new()
	hf2.generate_board(3)
	var caster_u := Unit.new()
	caster_u.is_player = true
	caster_u.bonus_range = 1
	caster_u.board = hf2
	caster_u.board_pos = Vector2i.ZERO
	var ally_u := Unit.new()
	ally_u.is_player = true
	ally_u.board = hf2
	ally_u.board_pos = Vector2i(2, 0)
	hf2.register_unit(caster_u, Vector2i.ZERO)
	hf2.register_unit(ally_u, Vector2i(2, 0))
	var ally_tt := TargetType.new()
	ally_tt.type = TargetType.TargetCategory.ALLY
	ally_tt.cell_range = 1
	var shield_eff := ShieldEffect.new()
	shield_eff.target_type = ally_tt
	var ally_card := Card.new()
	ally_card.effects = [shield_eff]
	var ally_cells := ally_card.get_valid_cells(caster_u, hf2)
	_assert(Vector2i(2, 0) in ally_cells, "TargetCategory.ALLY respects bonus_range=+1")

	var e_rng_u := Unit.new()
	e_rng_u.is_player = false
	e_rng_u.bonus_range = 1
	var e_atk := DamageEffect.new()
	e_atk.target_type = TargetType.make_enemy(1)
	var e_card := Card.new()
	e_card.effects = [e_atk]
	var badges := CombatEnemyAI.get_card_intent_badges(e_card, e_rng_u)
	var has_rng_2 := false
	for b in badges:
		if str(b.get("text", "")) == "RNG 2":
			has_rng_2 = true
	_assert(has_rng_2, "Enemy intent badges include bonus_range=+1 (RNG 2)")
	caster_u.free()
	ally_u.free()
	e_rng_u.free()
	hf2.free()

	# Gilded Knuckles dominant sin bonus damage hits enemy (not self)
	GameStateNode.reset_run("Gilded Broker")
	GameStateNode.souls = 0
	var gk_card := CardLibrary.get_card_by_id(&"gilded_knuckles")
	GameStateNode.deck.clear()
	GameStateNode.deck.append(gk_card)
	var hf_gk := HexField.new()
	hf_gk.generate_board(3)
	var p_gk := Unit.new()
	p_gk.is_player = true
	p_gk.max_hp = 40
	p_gk.hp = 40
	p_gk.board = hf_gk
	p_gk.board_pos = Vector2i.ZERO
	var e_gk := Unit.new()
	e_gk.is_player = false
	e_gk.max_hp = 30
	e_gk.hp = 30
	e_gk.board = hf_gk
	e_gk.board_pos = Vector2i(1, 0)
	hf_gk.register_unit(p_gk, Vector2i.ZERO)
	hf_gk.register_unit(e_gk, Vector2i(1, 0))
	var eh_gk := CardEffectHandler.new()
	eh_gk.execute_card(gk_card, p_gk, Vector2i(1, 0), hf_gk, null, 0, false, 0)
	_assert(e_gk.hp == 19, "Gilded Knuckles deals 6+5=11 dmg to enemy when Greed is dominant (30 -> %d)" % e_gk.hp)
	_assert(p_gk.hp == 40, "Gilded Knuckles bonus damage does not hit player (40 -> %d)" % p_gk.hp)
	eh_gk.free()
	p_gk.free()
	e_gk.free()
	hf_gk.free()

	# RIVAL targeting fallback when preferred target is out of reach
	var prev_mp := NetworkManager.is_multiplayer
	NetworkManager.is_multiplayer = true
	var hf_riv := HexField.new()
	hf_riv.generate_board(3)
	var rival_e := Unit.new()
	rival_e.is_player = false
	rival_e.ai_targeting = Unit.AITargeting.RIVAL
	rival_e.board_pos = Vector2i.ZERO
	var p_low := Player.new()
	p_low.hp = 20
	p_low.board_pos = Vector2i(1, 0)
	var p_high := Player.new()
	p_high.hp = 50
	p_high.board_pos = Vector2i(3, 0)
	var coop_dict := {1: p_low, 2: p_high}
	_assert(CombatEnemyAI.choose_target_player(rival_e, Vector2i.ZERO, hf_riv, p_low, coop_dict, -1) == p_high, "RIVAL prefers highest-HP player when unrestricted")
	_assert(CombatEnemyAI.choose_target_player(rival_e, Vector2i.ZERO, hf_riv, p_low, coop_dict, 1) == p_low, "RIVAL falls back to reachable player when Rival is out of range")
	NetworkManager.is_multiplayer = prev_mp
	rival_e.free()
	p_low.free()
	p_high.free()
	hf_riv.free()

	# Multiplayer actor_ctx prevents damage desync between Host (0 Souls, Wrath dominant) and Client (60 Souls, Greed dominant)
	GameStateNode.reset_run("Cinder Zealot")
	GameStateNode.souls = 0
	var hf_mp := HexField.new()
	hf_mp.generate_board(3)
	var host_p := Player.new()
	host_p.is_player = true
	host_p.board = hf_mp
	host_p.board_pos = Vector2i(-2, 0)
	var peer2_p := Player.new()
	peer2_p.is_player = true
	peer2_p.board = hf_mp
	peer2_p.board_pos = Vector2i.ZERO
	var enemy_mp := Unit.new()
	enemy_mp.is_player = false
	enemy_mp.max_hp = 30
	enemy_mp.hp = 30
	enemy_mp.board = hf_mp
	enemy_mp.board_pos = Vector2i(1, 0)
	hf_mp.register_unit(host_p, Vector2i(-2, 0))
	hf_mp.register_unit(peer2_p, Vector2i.ZERO)
	hf_mp.register_unit(enemy_mp, Vector2i(1, 0))
	var remote_ctx := {
		"souls": 60,
		"dominant_sin": "Greed",
		"deck_sin_counts": {Card.Sin.GREED: 6},
		"hand_weight": 10,
		"burden_in_hand": true,
		"relics": ["gravity_anchor", "lead_pendulum"],
	}
	var eh_mp := CardEffectHandler.new()
	var gk_mp := CardLibrary.get_card_by_id(&"gilded_knuckles")
	eh_mp.execute_card(gk_mp, peer2_p, Vector2i(1, 0), hf_mp, null, 0, false, 0, remote_ctx)
	# Gilded Knuckles: 6 base + floor(60/20)=3 soul bonus + 5 dominant Greed = 14 dmg
	_assert(enemy_mp.hp == 16, "Remote Gilded Knuckles uses Peer 2 actor_ctx (60 Souls + Greed dom = 14 dmg; 30 -> %d)" % enemy_mp.hp)
	_assert(GameStateNode.souls == 0, "Remote actor_ctx does not mutate Host GameStateNode.souls")
	# Gravity Anchor override works independently of local GameStateNode.relics
	hf_mp.active_gravity_anchor_override = 1
	hf_mp.push_unit(enemy_mp, Vector2i.ZERO, 1)
	hf_mp.active_gravity_anchor_override = -1
	_assert(enemy_mp.hp == 12, "Gravity Anchor override applies 4 slam dmg even when local peer lacks relic (16 -> %d)" % enemy_mp.hp)
	eh_mp.free()
	host_p.free()
	peer2_p.free()
	enemy_mp.free()
	hf_mp.free()

	# Co-op Enemy Targeting Tutorial full 5-turn mathematical puzzle verification
	var hf_tt := HexField.new()
	hf_tt.generate_board(3)
	var tp := Player.new()
	tp.hp = 25; tp.max_hp = 25; tp.shield = 0; tp.vulnerable = 0; tp.board_pos = Vector2i(-3, 1)
	var t_squire := Player.new()
	t_squire.hp = 10; t_squire.max_hp = 40; t_squire.shield = 0; t_squire.vulnerable = 0; t_squire.board_pos = Vector2i(-1, 2)
	var t_paladin := Player.new()
	t_paladin.hp = 60; t_paladin.max_hp = 60; t_paladin.shield = 15; t_paladin.vulnerable = 0; t_paladin.board_pos = Vector2i(0, -1)
	var t_martyr := Player.new()
	t_martyr.hp = 18; t_martyr.max_hp = 40; t_martyr.shield = 0; t_martyr.vulnerable = 4; t_martyr.board_pos = Vector2i(2, 1)
	var tut_coop := {1: tp, 2: t_squire, 3: t_paladin, 4: t_martyr}
	var te := Unit.new()
	te.is_player = false
	# Turn 1: NEAREST at (-3,2) Rng 3
	te.ai_targeting = Unit.AITargeting.NEAREST
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(-3, 2), hf_tt, tp, tut_coop, 3) == tp, "MP Tut T1: Staying at (-3,1) gets targeted by NEAREST")
	tp.board_pos = Vector2i(-1, -1)
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(-3, 2), hf_tt, tp, tut_coop, 3) == t_squire, "MP Tut T1: Moving to (-1,-1) diverts NEAREST to Wounded Squire")
	# Turn 2: STALKER at (0,-3) Rng 4
	te.ai_targeting = Unit.AITargeting.STALKER
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(0, -3), hf_tt, tp, tut_coop, 4) == tp, "MP Tut T2: Staying at (-1,-1) gets targeted by STALKER")
	tp.board_pos = Vector2i(0, -2)
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(0, -3), hf_tt, tp, tut_coop, 4) == t_paladin, "MP Tut T2: Stepping closer to (0,-2) diverts STALKER to Iron Paladin")
	# Turn 3: HUNTER at (2,-3) Rng 2
	te.ai_targeting = Unit.AITargeting.HUNTER
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(2, -3), hf_tt, tp, tut_coop, 2) == tp, "MP Tut T3: Staying at (0,-2) gets targeted by HUNTER")
	tp.board_pos = Vector2i(0, 0)
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(2, -3), hf_tt, tp, tut_coop, 2) == t_paladin, "MP Tut T3: Moving to (0,0) leaves HUNTER range -> hits Iron Paladin")
	# Turn 4: RIVAL at (1,2) Rng 2, ZEALOT at (2,0) Rng 2, BREAKER at (1,-2) Rng 2
	tp.board_pos = Vector2i(1, 0)
	te.ai_targeting = Unit.AITargeting.RIVAL
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(1, 2), hf_tt, tp, tut_coop, 2) == tp, "MP Tut T4: Stepping to (1,0) gets targeted by RIVAL")
	tp.board_pos = Vector2i(2, -1)
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(1, 2), hf_tt, tp, tut_coop, 2) == t_martyr, "MP Tut T4: North path (2,-1) diverts RIVAL to Cursed Martyr")
	te.ai_targeting = Unit.AITargeting.ZEALOT
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(2, 0), hf_tt, tp, tut_coop, 2) == t_martyr, "MP Tut T4: ZEALOT ignores player at (2,-1) and targets Cursed Martyr (4 Vuln)")
	te.ai_targeting = Unit.AITargeting.BREAKER
	_assert(CombatEnemyAI.choose_target_player(te, Vector2i(1, -2), hf_tt, tp, tut_coop, 2) == t_paladin, "MP Tut T4: BREAKER ignores player at (2,-1) and targets Iron Paladin (15 Shd)")
	_assert(hf_tt.hex_distance(Vector2i(2, -1), Vector2i(3, 0)) == 2, "MP Tut T5: Bag of Gold at (3,0) is 2 steps from (2,-1)")
	# Verify Unit.get_ai_tag() and Card.get_description() used by Board Inspector hover
	te.ai_targeting = Unit.AITargeting.RIVAL
	_assert(str(te.get_ai_tag().get("label", "")) == "RIVAL", "Unit.get_ai_tag() returns RIVAL badge")
	var sample_ec := CardLibrary.make_card("Test Strike", 1, [Card.Sin.WRATH], [Fx.damage(6, 1)], "", "Common", &"test_hover_ec", 1)
	_assert(sample_ec.get_description().length() > 0, "Card.get_description() returns non-empty text for Board Inspector")
	# Every starter deck card across all classes MUST resolve via CardLibrary.get_card_by_id() for multiplayer RPCs
	for arch in ["Velvet Dancer", "Hollow Maw", "Cinder Zealot", "Mirror Thief", "Gilded Broker", "Iron Sleeper", "Fallen Sovereign", "Apostate"]:
		for sc in CardLibrary.create_starter_deck(arch):
			var resolved := CardLibrary.get_card_by_id(sc.get_effective_id())
			_assert(resolved != null, "Starter card '%s' (%s) resolves via get_card_by_id()" % [sc.name, String(sc.get_effective_id())])
	_assert(CardLibrary.get_card_by_id(&"bolt") != null, "Bolt resolves via get_card_by_id()")
	_assert(CardLibrary.get_card_by_id(&"obsession") != null, "Obsession resolves via get_card_by_id()")
	_assert(CardLibrary.get_card_by_id(&"fleet_step") != null, "Fleet Step resolves via get_card_by_id()")

	# Full end-to-end steal -> hand -> play -> bonus move test for Flame Wave inside a real GameScene
	GameStateNode.reset_run("Mirror Thief")
	NetworkManager.is_multiplayer = false
	var gs_scene := load("res://main_game/game_scene.tscn") as PackedScene
	var gs_fw := gs_scene.instantiate()
	add_child(gs_fw)
	await get_tree().process_frame
	gs_fw.is_player_turn = true
	gs_fw.energy = 5
	# Position player at (-2, 0) and first living enemy at (1, 0) with Flame Wave at front of enemy_hand
	var target_e: Unit = null
	for en_fw in gs_fw.enemies:
		if is_instance_valid(en_fw) and en_fw.hp > 0:
			target_e = en_fw
			break
	_assert(target_e != null, "GameScene spawned at least one enemy for steal-and-play test")
	if target_e != null:
		gs_fw.hex_field.unregister_unit(gs_fw.player)
		gs_fw.hex_field.unregister_unit(target_e)
		# Clear any other enemies off the line between (-2, 0) and (1, 0)
		for other_e in gs_fw.enemies:
			if other_e != target_e and is_instance_valid(other_e) and other_e.hp > 0:
				gs_fw.hex_field.unregister_unit(other_e)
				other_e.board_pos = Vector2i(0, 2)
				gs_fw.hex_field.register_unit(other_e, other_e.board_pos)
		gs_fw.hex_field.tile_objects.clear()
		gs_fw.player.board_pos = Vector2i(-2, 0)
		gs_fw.hex_field.register_unit(gs_fw.player, Vector2i(-2, 0))
		target_e.max_hp = 40
		target_e.hp = 40
		target_e.shield = 0
		target_e.burn = 0
		target_e.footprint_offsets = [Vector2i.ZERO]
		target_e.board_pos = Vector2i(1, 0)
		gs_fw.hex_field.register_unit(target_e, Vector2i(1, 0))
		var fw_enemy := CardLibrary.get_card_by_id(&"b_inc_lash")
		target_e.enemy_hand.push_front(fw_enemy)
		var allure := CardLibrary.get_card_by_id(&"borrowed_allure")
		gs_fw.current_hand.append(allure)
		gs_fw.hand.display_hand(gs_fw.current_hand, gs_fw.energy)
		# Step 1: Cast Borrowed Allure on enemy to steal Flame Wave, then finish Borrowed Allure's own pending move
		gs_fw._execute_card_for_actor(gs_fw.player, allure, target_e.board_pos, false, true, gs_fw._build_local_actor_ctx())
		if gs_fw._pending_move_steps > 0:
			gs_fw._on_hex_clicked(gs_fw.player.board_pos)
		var stolen_fw: Card = null
		for hc in gs_fw.current_hand:
			if hc != null and hc.get_effective_id() == &"b_inc_lash":
				stolen_fw = hc
				break
		_assert(stolen_fw != null, "Borrowed Allure actually steals Flame Wave into player's current_hand")
		if stolen_fw != null:
			var hp_before := target_e.hp
			var burn_before := target_e.burn
			var energy_before: int = gs_fw.energy
			# Step 2 (Phase 1 - Move): Click stolen Flame Wave ([Move(1), Line Damage 11, Line Burn 3])
			var stolen_ui: CardUI = null
			for cui in gs_fw.hand.card_uis:
				if is_instance_valid(cui) and cui.card == stolen_fw:
					stolen_ui = cui
					break
			_assert(stolen_ui != null, "Stolen Flame Wave has a live CardUI in hand")
			gs_fw._on_card_clicked(stolen_ui, stolen_fw)
			_assert(gs_fw.valid_target_cells.has(Vector2i(-1, 0)), "Stolen Flame Wave ([Move, Attack]) highlights adjacent move hex first")
			gs_fw._on_hex_clicked(Vector2i(-1, 0))
			_assert(gs_fw.player.board_pos == Vector2i(-1, 0), "Phase 1 moves player to (-1, 0)")
			_assert(gs_fw._pending_followup_card == stolen_fw, "Phase 1 transitions into Phase 2 follow-up aiming for Flame Wave")
			_assert(gs_fw.valid_target_cells.has(target_e.board_pos), "Phase 2 highlights enemy hex as valid follow-up target from new position")
			# Step 3 (Phase 2 - Follow-up Attack): Aim at enemy hex
			gs_fw._on_hex_clicked(target_e.board_pos)
			_assert(target_e.hp == hp_before - 11, "Phase 2 deals 11 line damage (%d -> %d)" % [hp_before, target_e.hp])
			_assert(target_e.burn == burn_before + 3, "Phase 2 applies 3 Burn (%d -> %d)" % [burn_before, target_e.burn])
			_assert(gs_fw.energy == energy_before - stolen_fw.cost, "Two-phase Flame Wave only spends energy once (%d -> %d)" % [energy_before, gs_fw.energy])
			_assert(gs_fw._pending_followup_card == null, "Follow-up state clears cleanly after Phase 2")

			# Also verify [Attack, Move] order (Skirmish Waltz: [Damage(7, 1), Move(2)]) still attacks first, then moves!
			gs_fw.hex_field.unregister_unit(target_e)
			target_e.board_pos = Vector2i(0, 0)
			gs_fw.hex_field.register_unit(target_e, target_e.board_pos)
			var waltz := CardLibrary.get_card_by_id(&"skirmish_waltz")
			gs_fw.current_hand.append(waltz)
			gs_fw.hand.display_hand(gs_fw.current_hand, gs_fw.energy)
			var waltz_ui: CardUI = null
			for cui in gs_fw.hand.card_uis:
				if is_instance_valid(cui) and cui.card == waltz:
					waltz_ui = cui
					break
			var hp_waltz_before := target_e.hp
			gs_fw._on_card_clicked(waltz_ui, waltz)
			_assert(gs_fw.valid_target_cells.has(Vector2i(0, 0)), "Skirmish Waltz ([Attack, Move]) highlights adjacent enemy first")
			gs_fw._on_hex_clicked(Vector2i(0, 0))
			_assert(target_e.hp == hp_waltz_before - 7, "Skirmish Waltz deals 7 damage first (%d -> %d)" % [hp_waltz_before, target_e.hp])
			_assert(gs_fw._pending_move_steps == 2, "Skirmish Waltz grants 2 bonus move steps afterward (got %d)" % gs_fw._pending_move_steps)
			gs_fw._on_hex_clicked(Vector2i(-2, 0))
			_assert(gs_fw.player.board_pos == Vector2i(-2, 0) and gs_fw._pending_move_steps == 1, "Player steps 1 hex after Skirmish Waltz")
			gs_fw._on_hex_clicked(Vector2i(-2, 0))
			_assert(gs_fw._pending_move_steps == 0, "Clicking hero finishes remaining bonus move steps cleanly")

		# Verify Spark of Dawn triggers on a player's first turn even if co-op partner already incremented turn_number
		GameStateNode.add_relic(&"spark_of_dawn")
		gs_fw._local_first_turn_done = false
		gs_fw.turn_number = 2
		gs_fw._start_player_turn(false)
		_assert(gs_fw.energy == gs_fw.max_energy + 2, "Spark of Dawn grants +2 Energy on local first turn even when turn_number == 2 (got %d)" % gs_fw.energy)
		gs_fw.turn_number = 3
		gs_fw._start_player_turn(false)
		_assert(gs_fw.energy == gs_fw.max_energy, "Spark of Dawn does NOT re-trigger on local second turn (got %d)" % gs_fw.energy)

		# Verify Overdue Tribute (-2 next card cost) un-grays discounted cards in Hand UI
		gs_fw.energy = 1
		var ot_card := CardLibrary.get_card_by_id(&"overdue_tribute")
		var heavy_3 := CardLibrary.get_card_by_id(&"rapture_in_motion")
		var cost_2 := CardLibrary.get_card_by_id(&"crowns_decree")
		gs_fw.current_hand.clear()
		gs_fw.current_hand.append(ot_card)
		gs_fw.current_hand.append(cost_2)
		gs_fw.current_hand.append(heavy_3)
		gs_fw.hand.cost_discount = 0
		gs_fw.hand.display_hand(gs_fw.current_hand, gs_fw.energy, false)
		# Play Overdue Tribute (costs 1 -> energy becomes 0, next_card_discount becomes 2)
		gs_fw._execute_card_for_actor(gs_fw.player, ot_card, gs_fw.player.board_pos, false, true, gs_fw._build_local_actor_ctx())
		_assert(gs_fw.next_card_discount == 2 and gs_fw.energy == 0, "Overdue Tribute sets next_card_discount=2 with 0 energy left")
		var ui_cost2: CardUI = null
		var ui_cost3: CardUI = null
		for cui in gs_fw.hand.card_uis:
			if is_instance_valid(cui) and cui.card == cost_2:
				ui_cost2 = cui
			elif is_instance_valid(cui) and cui.card == heavy_3:
				ui_cost3 = cui
		_assert(ui_cost2 != null and ui_cost2.playable, "2-cost card is NOT grayed out at 0 energy with Overdue Tribute (-2) active")
		_assert(ui_cost3 != null and not ui_cost3.playable, "3-cost card stays grayed out at 0 energy with Overdue Tribute (-2) active")

		# Verify enemy flavor text & right-side inspector pinning (no Intent text, stays visible on empty hover)
		if target_e.flavor_text == "":
			target_e.flavor_text = EnemyEncounters.get_flavor_for_name(target_e.unit_name)
		_assert(target_e.flavor_text != "", "Enemy '%s' has non-empty flavor text" % target_e.unit_name)
		gs_fw.selected_card = null
		gs_fw._pending_move_steps = 0
		gs_fw._pending_followup_card = null
		gs_fw._on_hex_clicked(target_e.board_pos)
		_assert(gs_fw._pinned_inspector_unit == target_e and gs_fw.board_inspector_panel.visible, "Clicking enemy without a card pins right-side inspector")
		var inspector_texts: Array[String] = []
		for ch in gs_fw.board_inspector_vbox.get_children():
			if ch is Label:
				inspector_texts.append((ch as Label).text)
		var joined_insp := "\n".join(inspector_texts)
		_assert(not ("Intent:" in joined_insp), "Right-side inspector omits Intent line")
		_assert(target_e.flavor_text in joined_insp, "Right-side inspector displays enemy flavor text")
		var empty_c := Vector2i(-1, 1)
		for cand in gs_fw.hex_field.cells.keys():
			if gs_fw.hex_field.get_unit_at(cand) == null and gs_fw.hex_field.get_tile_object(cand) == HexField.TileObject.NONE:
				empty_c = cand
				break
		gs_fw._on_hex_hovered(empty_c)
		_assert(gs_fw.board_inspector_panel.visible and gs_fw._pinned_inspector_unit == target_e, "Pinned enemy inspector stays visible when hovering empty hex")
		gs_fw._on_hex_clicked(empty_c)
		_assert(gs_fw._pinned_inspector_unit == null and not gs_fw.board_inspector_panel.visible, "Clicking empty hex unpins and hides inspector")

	# Verify all 8 newly animated enemies load idle, walk, attack, and hit SpriteFrames
	var anim_enemies := ["Ash Hellhound", "Scythe Reaper", "Choir Acolyte", "Succubus", "Headless Executioner", "Crimson Duelist", "Inquisitor Knight", "Gilded Golem", "Censer Bearer", "Ash Centipede", "Stone Gargoyle", "Soul Leech", "Gilded Mimic", "Plague Doctor", "Phantom Siren", "Ember Spider"]
	for en_name in anim_enemies:
		var u_anim := Unit.new()
		u_anim.unit_name = en_name
		u_anim.is_player = false
		u_anim.enemy_tier = Unit.EnemyTier.STANDARD
		u_anim._load_default_portrait()
		var sf_ok := u_anim._sprite_node != null and u_anim._sprite_node.sprite_frames != null
		var has_all := sf_ok and u_anim._sprite_node.sprite_frames.has_animation("walk") and u_anim._sprite_node.sprite_frames.has_animation("attack") and u_anim._sprite_node.sprite_frames.has_animation("hit")
		_assert(has_all, "Animated strips (walk/attack/hit) loaded for %s" % en_name)
		u_anim.free()
	var anim_bosses := ["Lilith, Velvet Sovereign", "Asmodeus, Siren Chorister", "Glutus, the Endless Maw", "Baelzebub, Plague Kettle", "Incendio, Ember Tyrant", "Cindermaw, Berserker", "Malifis, Hollow Mirror", "Siren of Spite", "Midas, Gilded Collector", "Mammon, Debt Broker", "Torporus, Mire Colossus", "Morphea, Dream Weaver", "Hubris, Lord of Pride", "Lucifer, Morning Star"]
	for b_name in anim_bosses:
		var b_anim := Unit.new()
		b_anim.unit_name = b_name
		b_anim.is_player = false
		b_anim.enemy_tier = Unit.EnemyTier.BOSS
		b_anim._load_default_portrait()
		var b_ok := b_anim._sprite_node != null and b_anim._sprite_node.sprite_frames != null
		var b_all := b_ok and b_anim._sprite_node.sprite_frames.has_animation("walk") and b_anim._sprite_node.sprite_frames.has_animation("attack") and b_anim._sprite_node.sprite_frames.has_animation("signature") and b_anim._sprite_node.sprite_frames.has_animation("hit")
		_assert(b_all, "Boss animated strips (walk/attack/signature/hit) loaded for %s" % b_name)
		b_anim.free()
	for m_path in [
		"res://assets/music/combat_theme.mp3",
		"res://assets/music/combat_theme_2.mp3",
		"res://assets/music/combat_theme_3.mp3",
		"res://assets/music/combat_low_1.mp3",
		"res://assets/music/combat_low_2.mp3",
		"res://assets/music/combat_low_3.mp3",
		"res://assets/music/boss_theme.mp3",
		"res://assets/music/boss_lust.mp3",
		"res://assets/music/boss_gluttony.mp3",
		"res://assets/music/boss_wrath.mp3",
		"res://assets/music/boss_envy.mp3",
		"res://assets/music/boss_greed.mp3",
		"res://assets/music/boss_sloth.mp3",
		"res://assets/music/boss_pride.mp3",
	]:
		_assert(ResourceLoader.exists(m_path) and load(m_path) is AudioStream, "Music track loads as AudioStream: %s" % m_path.get_file())

	# Verify no duplicate encounters across a full run
	var seen_enc_ids: Dictionary = {}
	var tracked_used: Array[String] = []
	var dup_found := false
	for step_i in range(28):
		var act_pick := 1 if step_i < 8 else (2 if step_i < 16 else 3)
		var enc_pick := EnemyEncounters.pick_encounter_for_act(act_pick, tracked_used)
		var eid := str(enc_pick.get("id", ""))
		if seen_enc_ids.has(eid):
			dup_found = true
			break
		seen_enc_ids[eid] = true
		tracked_used.append(eid)
	_assert(not dup_found and seen_enc_ids.size() == 28, "28 consecutive encounters across Acts 1-3 never repeat (%d unique)" % seen_enc_ids.size())

	# Verify 3 Acts + Secret Act 4 progression
	GameStateNode.reset_run("Fallen Sovereign")
	_assert(GameStateNode.levels.size() == 4 and GameStateNode.levels[2].is_boss and GameStateNode.levels[3].level_name == "The True Gate", "Campaign has 3 main acts + Secret Act 4 ('The True Gate')")
	GameStateNode.active_node_name = "act_finale"
	GameStateNode.corruption = 0
	GameStateNode.mark_level_cleared(GameStateNode.levels[2])
	_assert(GameStateNode.run_won == true, "Clearing Act 3 while On the Balance ends run as victory")
	GameStateNode.reset_run("Fallen Sovereign")
	GameStateNode.active_node_name = "act_finale"
	GameStateNode.corruption = -2
	GameStateNode.mark_level_cleared(GameStateNode.levels[2])
	_assert(not GameStateNode.run_won and GameStateNode.current_act == 4, "Clearing Act 3 while Pure unlocks Secret Act 4 instead of ending run")
	GameStateNode.active_node_name = "act_finale"
	GameStateNode.mark_level_cleared(GameStateNode.levels[3])
	_assert(GameStateNode.run_won == true, "Clearing Secret Act 4 completes the run")
	gs_fw.queue_free()
	await get_tree().process_frame
	te.free()
	tp.free()
	t_squire.free()
	t_paladin.free()
	t_martyr.free()
	hf_tt.free()
	GameStateNode.reset_run("Cinder Zealot")

func _test_all_cards_relics_and_events_integrity() -> void:
	# Every draftable/builtin/event card has unique ID, valid cost, description, and O(1) lookup
	var seen_card_ids: Dictionary = {}
	var bad_cards: Array[String] = []
	var all_cards: Array[Card] = CardLibrary.get_all_cards()
	all_cards.append_array(CardLibrary.get_event_cards())
	for c in all_cards:
		if c == null:
			bad_cards.append("null")
			continue
		var cid := c.get_effective_id()
		if cid == &"" or seen_card_ids.has(cid) or c.name.strip_edges() == "" or c.cost < 0:
			bad_cards.append("%s (%s)" % [c.name, String(cid)])
		seen_card_ids[cid] = true
		if CardLibrary.get_card_by_id(cid) == null:
			bad_cards.append("unresolvable:%s" % String(cid))
	_assert(bad_cards.is_empty(), "All %d player/event cards have unique IDs, valid costs, and resolve via get_card_by_id() (bad=%s)" % [all_cards.size(), str(bad_cards)])

	# Every enemy & boss card resolves via CardLibrary.get_card_by_id() for multiplayer stealing
	var bad_enemy_cards: Array[String] = []
	for t in EnemyEncounters.get_encounter_templates():
		for cfg in t["build"].call(1.0):
			for ec in cfg.get("deck_cards", []):
				if ec is Card and CardLibrary.get_card_by_id((ec as Card).get_effective_id()) == null:
					bad_enemy_cards.append(String((ec as Card).get_effective_id()))
	for s in [Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH, Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE]:
		for bcfg in EnemyEncounters.get_bosses_for_sin(s, Vector2i.ZERO, 1.0):
			for ec in bcfg.get("deck_cards", []):
				if ec is Card and CardLibrary.get_card_by_id((ec as Card).get_effective_id()) == null:
					bad_enemy_cards.append(String((ec as Card).get_effective_id()))
	_assert(bad_enemy_cards.is_empty(), "Every enemy & boss card resolves via CardLibrary.get_card_by_id() (missing=%s)" % str(bad_enemy_cards))

	# Every relic & virtue has unique ID, name, and description
	var seen_rel: Dictionary = {}
	var bad_rel: Array[String] = []
	var all_rel: Array = RelicLibrary.get_all_relics()
	all_rel.append_array(RelicLibrary.get_all_virtues())
	for r in all_rel:
		if r == null or r.id == &"" or seen_rel.has(r.id) or str(r.name).strip_edges() == "" or str(r.description).strip_edges() == "":
			bad_rel.append(str(r.id) if r != null else "null")
		else:
			seen_rel[r.id] = true
	_assert(bad_rel.is_empty() and seen_rel.size() >= 25, "All %d relics & virtues have unique IDs and metadata (bad=%s)" % [seen_rel.size(), str(bad_rel)])

	# Every event has unique ID, title, text, choices, and pick_event_for_act avoids repeats
	var seen_ev: Dictionary = {}
	var bad_ev: Array[String] = []
	for ev in EventLibrary.get_all_events():
		var eid := StringName(str(ev.get("id", "")))
		var choices: Array = ev.get("choices", [])
		if eid == &"" or seen_ev.has(eid) or str(ev.get("title", "")).strip_edges() == "" or choices.is_empty():
			bad_ev.append(String(eid))
		seen_ev[eid] = true
	_assert(bad_ev.is_empty() and seen_ev.size() >= 10, "All %d events have unique IDs, titles, and choices (bad=%s)" % [seen_ev.size(), str(bad_ev)])
	var used_evs: Array[StringName] = []
	var ev_dup := false
	for _i in range(mini(10, seen_ev.size())):
		var picked := EventLibrary.pick_event_for_act(1, used_evs)
		var pid := StringName(str(picked.get("id", "")))
		if pid in used_evs:
			ev_dup = true
			break
		used_evs.append(pid)
	_assert(not ev_dup, "EventLibrary.pick_event_for_act() avoids repeating used_event_ids")

func _test_combat_status_edge_cases() -> void:
	var hf := HexField.new()
	hf.generate_board(2)
	var u := Unit.new()
	u.is_player = false
	u.max_hp = 50
	u.hp = 50
	u.shield = 6
	u.temp_hp = 5
	u.board = hf
	u.board_pos = Vector2i(0, 0)
	hf.register_unit(u, u.board_pos)
	# Shield (6) -> Temp HP (5) -> HP (50) on 15 dmg => shield=0, temp_hp=0, hp=46
	u.take_damage(15)
	_assert(u.shield == 0 and u.temp_hp == 0 and u.hp == 46, "Damage absorbs Shield -> Temp HP -> HP (hp=%d)" % u.hp)
	# Vulnerable (+50% dmg): 10 -> 15 dmg (46 -> 31)
	u.vulnerable = 2
	u.take_damage(10)
	_assert(u.hp == 31, "Vulnerable increases incoming damage by +50%% (46 -> %d)" % u.hp)
	u.tick_turn_statuses()
	_assert(u.vulnerable == 1, "Vulnerable decays by 1 on turn tick (got %d)" % u.vulnerable)
	# Burn ticks self for burn (4) and adjacent unit for floor(burn * 0.5) = 2, then decays to 3
	u.vulnerable = 0
	var adj := Unit.new()
	adj.is_player = false
	adj.max_hp = 30
	adj.hp = 30
	adj.board = hf
	adj.board_pos = Vector2i(1, 0)
	hf.register_unit(adj, adj.board_pos)
	u.burn = 4
	u.tick_burn()
	_assert(u.hp == 27 and adj.hp == 28 and u.burn == 3, "Burn deals 4 self, 2 splash to adjacent, decays to 3 (u=%d, adj=%d, burn=%d)" % [u.hp, adj.hp, u.burn])
	adj.free()
	u.free()
	hf.free()

func _test_save_manager_roundtrip() -> void:
	# Preserve any real user save file before testing SP save/load round-trip
	var save_path := SaveManager._save_path(false)
	var had_prev := FileAccess.file_exists(save_path)
	var prev_bytes := FileAccess.get_file_as_bytes(save_path) if had_prev else PackedByteArray()
	GameStateNode.reset_run("Apostate")
	GameStateNode.current_act = 2
	GameStateNode.current_hp = 33
	GameStateNode.souls = 77
	GameStateNode.corruption = -2
	GameStateNode.add_relic(&"spark_of_dawn")
	GameStateNode.add_virtue(&"virtue_patience")
	GameStateNode.used_encounter_ids = ["A", "B", "C"]
	GameStateNode.used_event_ids = [&"ev_test_1"]
	GameStateNode.story_flags["test_flag"] = true
	var saved := SaveManager.save_run(false)
	_assert(saved, "SaveManager.save_run(false) succeeds")
	GameStateNode.reset_run("Cinder Zealot")
	var loaded := SaveManager.load_run(false)
	_assert(loaded, "SaveManager.load_run(false) succeeds")
	_assert(GameStateNode.selected_character_name == "Apostate" and GameStateNode.current_act == 2 and GameStateNode.current_hp == 33 and GameStateNode.souls == 77, "Save round-trip preserves character, act, HP, and souls")
	_assert(GameStateNode.has_relic(&"spark_of_dawn") and GameStateNode.has_virtue(&"virtue_patience"), "Save round-trip preserves relics and virtues")
	_assert(GameStateNode.used_encounter_ids.size() == 3 and "B" in GameStateNode.used_encounter_ids and bool(GameStateNode.story_flags.get("test_flag", false)), "Save round-trip preserves used_encounter_ids and story_flags")
	# Restore previous save state cleanly
	if had_prev:
		var wf := FileAccess.open(save_path, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(prev_bytes)
			wf.close()
	else:
		SaveManager.delete_save(false)
	GameStateNode.reset_run("Cinder Zealot")
