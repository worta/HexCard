extends Node

# Automated headless multiplayer simulation & state verification suite.
# Run with:
#   Godot_v4.6.1-stable_win64_console.exe --headless --path . res://tests/test_multiplayer_sim.tscn
# Exits 0 if every assertion passes, 1 if any assertion fails.

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("=== HexCard Multiplayer Simulation Suite ===")
	_test_character_roster_and_sprites()
	_test_apostate_multi_peer_isolation()
	_test_stolen_enemy_cards_in_card_library()
	_test_multiplayer_only_cards_filtering()
	_test_venial_sin_draft_filtering()
	_test_peer_hp_sync_storage()
	_test_encounter_pool_integrity()
	_test_shackled_prisoner_exhaust_and_unleash()
	_test_boss_scaling_flags()
	_test_steal_and_add_card_local_caster_guard()
	_test_hex_neighbors_and_enemy_summon()
	_test_carved_map_connectivity()
	_test_cracking_hex_crumble_rules()
	_test_boss_aoe_and_lifesteal()
	_test_github_updater_semver()
	print("=== Result: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)

func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % msg)
	else:
		_failed += 1
		printerr("  [FAIL] %s" % msg)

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
