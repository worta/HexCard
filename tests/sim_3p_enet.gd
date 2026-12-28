extends Node

# Real 3-player localhost ENet simulation runner.
# Args (after "--"):
#   role=host | client2 | client3
#   port=24680
# Drives REAL NetworkManager ENet RPCs, real GameScene instances,
# 3 sequential combat rooms right up to the Act 1 Boss, and asserts state parity!

var role: String = "host"
var port: int = 24680
var _errors: Array[String] = []
var _checks: int = 0
var _room_entered: bool = false
var _last_node_id: String = ""
var _last_seed: int = 0
var _placement_done: bool = false
var _turn_synced_peer: int = -1
var _coop_card_seen: bool = false
var _run_started: bool = false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("role="):
			role = a.substr(5)
		elif a.begins_with("port="):
			port = a.substr(5).to_int()
	print("[%s] Starting 3P ENet sim on port %d" % [role, port])
	_run.call_deferred()

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("[%s][PASS] %s" % [role, msg])
	else:
		_errors.append(msg)
		printerr("[%s][FAIL] %s" % [role, msg])

func _wait_until(pred: Callable, timeout_s: float, label: String) -> bool:
	var elapsed := 0.0
	while elapsed < timeout_s:
		if pred.call():
			return true
		await get_tree().create_timer(0.05).timeout
		elapsed += 0.05
	_check(false, "TIMEOUT waiting for: " + label)
	return false

func _finish() -> void:
	if _errors.is_empty():
		print("[%s] === DONE: %d checks PASSED, 0 failed ===" % [role, _checks])
		get_tree().quit(0)
	else:
		printerr("[%s] === DONE: %d checks, %d FAILED ===" % [role, _checks, _errors.size()])
		for e in _errors:
			printerr("[%s]   - %s" % [role, e])
		get_tree().quit(1)

func _build_combat_level(act_num: int, node_seed: int) -> Level:
	seed(node_seed)
	var enc := EnemyEncounters.pick_encounter_for_act(act_num, [])
	var lvl := Level.new()
	lvl.act_number = act_num
	lvl.level_name = "Sim Room (%s)" % str(enc["id"])
	lvl.sin_type = Card.Sin.WRATH
	lvl.is_boss = false
	lvl.board_radius = 3
	lvl.enemy_configs = enc["enemies"]
	return lvl

func _mount_game_scene(act_num: int, node_seed: int) -> Node:
	for c in get_tree().root.get_children():
		if c.name == "ActiveSimGameScene":
			c.free()
	GameStateNode.current_act = act_num
	GameStateNode.current_level = _build_combat_level(act_num, node_seed)
	var gs: Node = load("res://main_game/game_scene.tscn").instantiate()
	gs.name = "ActiveSimGameScene"
	get_tree().root.add_child(gs)
	await get_tree().create_timer(0.25).timeout
	return gs

func _enemy_snapshot(gs: Node) -> String:
	var parts: Array[String] = []
	for e in gs.enemies:
		if is_instance_valid(e):
			parts.append("%s:%d/%d@(%d,%d)" % [e.unit_name, e.hp, e.max_hp, e.board_pos.x, e.board_pos.y])
	return "|".join(parts)

func _find_pid_by_class(cls_name: String) -> int:
	for pid in NetworkManager.get_ordered_peer_ids():
		if NetworkManager.get_peer_character_id(pid) == cls_name:
			return pid
	return -1

func _player_snapshot(gs: Node) -> String:
	var parts: Array[String] = []
	for pid in NetworkManager.get_ordered_peer_ids():
		var p = gs.coop_players.get(pid, null)
		if is_instance_valid(p):
			parts.append("P%d=%s:%d/%d@(%d,%d)" % [pid, p.character_class, p.hp, p.max_hp, p.board_pos.x, p.board_pos.y])
	return "|".join(parts)

func _run() -> void:
	NetworkManager.coop_node_entered.connect(func(nid: String, _nt: String, _el: bool, _fi: bool, ns: int):
		_last_node_id = nid
		_last_seed = ns
		_room_entered = true
	)
	NetworkManager.coop_placement_done.connect(func():
		_placement_done = true
	)
	NetworkManager.coop_active_peer_synced.connect(func(pid: int):
		_turn_synced_peer = pid
	)

	# --- 1. Configure distinct classes & Venial Sins ---
	if role == "host":
		NetworkManager.set_local_character(&"Velvet Dancer")
		NetworkManager.set_local_venial_sin(Card.Sin.WRATH)
		var err := NetworkManager.host_lan(port, "HostAlice")
		_check(err == OK, "ENet LAN server started")
		var got_3 := await _wait_until(func(): return NetworkManager.roster.size() == 3, 15.0, "3 peers in lobby")
		if not got_3:
			_finish()
			return
		_check(NetworkManager.roster.size() == 3, "Lobby has all 3 verified peers")
		var classes := []
		for pid in NetworkManager.get_ordered_peer_ids():
			classes.append(NetworkManager.get_peer_character_id(pid))
		_check(classes.has("Velvet Dancer") and classes.has("Apostate") and classes.has("Mirror Thief"), "Roster classes match: %s" % str(classes))
	elif role == "client2":
		NetworkManager.set_local_character(&"Apostate")
		NetworkManager.set_local_venial_sin(-1)
		await get_tree().create_timer(0.8).timeout
		var err := NetworkManager.join_lan("127.0.0.1", port, "BobApostate")
		_check(err == OK, "Client2 ENet connect initiated")
		if not await _wait_until(func(): return NetworkManager.roster.size() == 3, 15.0, "roster synced == 3"):
			_finish()
			return
	else:
		NetworkManager.set_local_character(&"Mirror Thief")
		NetworkManager.set_local_venial_sin(Card.Sin.GREED)
		await get_tree().create_timer(1.1).timeout
		var err := NetworkManager.join_lan("127.0.0.1", port, "CaraThief")
		_check(err == OK, "Client3 ENet connect initiated")
		if not await _wait_until(func(): return NetworkManager.roster.size() == 3, 15.0, "roster synced == 3"):
			_finish()
			return

	# --- 2. Start Co-op Run (no scene change auto-swap here; we mount game_scene directly) ---
	_run_started = false
	NetworkManager.coop_run_started.connect(func(_a: int, _s: int): _run_started = true)
	if role == "host":
		await get_tree().create_timer(0.4).timeout
		NetworkManager.start_coop_run()
	if not await _wait_until(func(): return _run_started, 10.0, "coop_run_started"):
		_finish()
		return
	_check(GameStateNode.selected_character_name == String(NetworkManager.local_character_id), "Local character initialized: %s" % GameStateNode.selected_character_name)
	_check(GameStateNode.deck.size() == (8 if role == "client2" else 10), "Starter deck size OK (%d)" % GameStateNode.deck.size())

	# Peer 2 (non-host Apostate) crafts a custom card before Combat 1!
	if role == "client2":
		var crafted_specs: Array[Dictionary] = [
			{"type": "damage", "value": 7, "range": 5, "pts": 3, "step": 2},
			{"type": "shield", "value": 6, "range": 0, "pts": 2, "step": 3},
		]
		GameStateNode.apostate_crafted = true
		GameStateNode.apostate_card_name = "Shatterbolt"
		GameStateNode.apostate_card_specs = crafted_specs
		ApostateForge.sync_card_to_deck(GameStateNode.deck, crafted_specs, "Shatterbolt")
		NetworkManager.sync_apostate_card("Shatterbolt", crafted_specs)

	# --- 3. Simulate 3 Sequential Combat Rooms leading up to the Act 1 Boss ---
	var room_seeds := [1001, 2002, 3003]
	var my_pid := 1 if role == "host" else multiplayer.get_unique_id()
	for r_idx in range(room_seeds.size()):
		var room_num := r_idx + 1
		var r_seed: int = room_seeds[r_idx]
		_room_entered = false
		_placement_done = false
		if role == "host":
			await get_tree().create_timer(0.6).timeout
			NetworkManager.rpc_enter_map_node.rpc("act1_r%d" % room_num, "combat", false, false, r_seed)
		if not await _wait_until(func(): return _room_entered, 10.0, "enter room %d" % room_num):
			_finish()
			return

		var gs := await _mount_game_scene(1, r_seed)
		_check(gs.coop_players.size() == 3, "Room %d spawned 3 players" % room_num)
		_check(gs.enemies.size() >= 1, "Room %d spawned %d enemies" % [room_num, gs.enemies.size()])
		_check(gs.hex_field.has_cell(Vector2i(-4, 0)), "Room %d co-op board radius == 4 (1 smaller)" % room_num)
		_check(gs._placement_phase, "Room %d started in placement phase" % room_num)

		# Verify Room 2+ preserved Room 1 HP changes across ALL peers!
		if room_num >= 2:
			await get_tree().create_timer(0.6).timeout
			var p1 = gs.coop_players.get(1, null)
			if is_instance_valid(p1):
				_check(p1.hp == 29, "Room %d synced Host HP == 29 (got %d)" % [room_num, p1.hp])
			var thief_pid := _find_pid_by_class("Mirror Thief")
			var p3 = gs.coop_players.get(thief_pid, null)
			if is_instance_valid(p3):
				_check(p3.hp == 22, "Room %d synced Mirror Thief HP == 22 (got %d)" % [room_num, p3.hp])

		# Pre-combat left-half placement test
		var target_place := Vector2i(-3, 0) if role == "host" else (Vector2i(-2, -1) if role == "client2" else Vector2i(-3, 1))
		NetworkManager.request_player_placement(target_place)
		if role == "host":
			# Host tries illegal right-half placement; must be rejected/ignored!
			NetworkManager.request_player_placement(Vector2i(2, 0))
			await get_tree().create_timer(0.7).timeout
			NetworkManager.finish_placement_phase()
		if not await _wait_until(func(): return _placement_done, 10.0, "room %d placement done" % room_num):
			_finish()
			return
		await get_tree().create_timer(0.5).timeout

		# Verify placement worked & illegal right-half placement didn't move anyone to x >= 0
		var my_p = gs.coop_players.get(my_pid, null)
		_check(is_instance_valid(my_p) and my_p.board_pos.x < 0, "Room %d player stayed on left half (%s)" % [room_num, str(my_p.board_pos if is_instance_valid(my_p) else Vector2i.ZERO)])
		print("[%s] STATE_R%d_PRE=%s || %s" % [role, room_num, _player_snapshot(gs), _enemy_snapshot(gs)])

		# Room 1: non-host Apostate (Peer 2) plays its custom card + verify HP dmg propagation!
		if room_num == 1:
			var e0 = gs.enemies[0]
			var e0_hp_before: int = e0.hp
			var apo_pid := _find_pid_by_class("Apostate")
			if role == "host":
				await get_tree().create_timer(0.3).timeout
				gs.active_actor_peer = apo_pid
				NetworkManager.rpc_sync_active_peer.rpc(apo_pid)
			await _wait_until(func(): return gs.active_actor_peer == apo_pid, 5.0, "active_actor_peer == Apostate")
			if role == "client2":
				NetworkManager.sync_apostate_card(GameStateNode.apostate_card_name, GameStateNode.apostate_card_specs)
				NetworkManager.request_play_card(ApostateForge.CARD_ID, e0.board_pos, false)
			await get_tree().create_timer(1.0).timeout
			var p2_node = gs.coop_players.get(apo_pid, null)
			_check(is_instance_valid(p2_node) and p2_node.shield == 6 and e0.hp == e0_hp_before - 7, "Room 1 non-host Apostate custom card executed on %s (e0 %d->%d, p2 shd=%d)" % [role, e0_hp_before, e0.hp, p2_node.shield if is_instance_valid(p2_node) else -1])

			# Simulate HP loss before Room 2 to verify cross-room HP sync!
			if role == "host":
				GameStateNode.current_hp = 29
				NetworkManager.sync_local_player_hp(29, GameStateNode.max_hp, GameStateNode.bonus_strength)
			elif role == "client3":
				GameStateNode.current_hp = 22
				NetworkManager.sync_local_player_hp(22, GameStateNode.max_hp, GameStateNode.bonus_strength)
			await get_tree().create_timer(0.4).timeout

		# Room 2: non-host Mirror Thief (Peer 3) plays a STOLEN enemy card + a co-op card!
		if room_num == 2:
			var e0 = gs.enemies[0]
			var e0_hp_before: int = e0.hp
			var thief_pid2 := _find_pid_by_class("Mirror Thief")
			if role == "host":
				NetworkManager.rpc_sync_active_peer.rpc(thief_pid2)
			await _wait_until(func(): return gs.active_actor_peer == thief_pid2, 5.0, "active_actor_peer == Mirror Thief")
			if role == "client3":
				# Play stolen enemy card e_ember_dart (range 4, 7 dmg) via RPC!
				var stolen := CardLibrary.get_card_by_id(&"e_ember_dart")
				gs.current_hand.append(stolen)
				NetworkManager.request_play_card(&"e_ember_dart", e0.board_pos, false)
			await get_tree().create_timer(1.0).timeout
			print("[%s] STATE_R2_STOLEN=%s -> e0=%d/%d (was %d)" % [role, _player_snapshot(gs), e0.hp, e0.max_hp, e0_hp_before])
			_check(e0.hp == e0_hp_before - 7, "Room 2 stolen enemy card dealt 7 dmg across %s (e0 %d->%d)" % [role, e0_hp_before, e0.hp])

			# Also play Multiplayer-only card Chorus of Desire (all allies within 3 hexes gain +6 SHD, +1 STR)
			if role == "client3":
				var mp_card := CardLibrary.get_card_by_id(&"mp_chorus_desire")
				if mp_card != null:
					gs.current_hand.append(mp_card)
					NetworkManager.request_play_card(&"mp_chorus_desire", my_p.board_pos, false)
			await get_tree().create_timer(0.9).timeout
			_check(is_instance_valid(my_p) and my_p.shield >= 6 and my_p.strength >= 1, "Room 2 co-op card Chorus of Desire granted +6 SHD & +1 STR on %s (shd=%d, str=%d)" % [role, my_p.shield if is_instance_valid(my_p) else -1, my_p.strength if is_instance_valid(my_p) else -1])

		# Room 3 (right before Act 1 Boss): verify everyone is synced & check boss readiness!
		if room_num == 3:
			seed(4004)
			var boss_cfg := EnemyEncounters.pick_boss_for_sin(Card.Sin.WRATH, Vector2i(2, 0), 1.0)
			_check(boss_cfg.has("name") and int(boss_cfg.get("tier", 0)) == Unit.EnemyTier.BOSS, "Room 3 -> Ready for Act 1 Boss: %s" % str(boss_cfg.get("name", "?")))
			print("[%s] STATE_R3_FINAL=%s || %s" % [role, _player_snapshot(gs), _enemy_snapshot(gs)])

		gs.free()
		await get_tree().create_timer(0.2).timeout

	_finish()
