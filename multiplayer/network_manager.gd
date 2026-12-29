extends Node

signal steam_status_changed(ready: bool, message: String)
signal lobby_created_signal(lobby_id: int)
signal lobby_joined_signal(lobby_id: int)
signal lobby_left_signal()
signal roster_changed(roster: Dictionary)
signal handshake_failed(reason: String)
signal coop_run_started(act_number: int, encounter_seed: int)
signal remote_card_play_received(actor_peer: int, card_id: StringName, target_cell: Vector2i, use_alt: bool, actor_ctx: Dictionary)
signal remote_end_turn_received(actor_peer: int, turn_order_value: int)
signal coop_hazards_synced(hazards_data: Array)
signal coop_crumble_synced(collapsed_cells: Array, next_cracking: Vector2i)
signal coop_map_synced(act_num: int, nodes_data: Array, current_id: String, cleared_ids: Array)
signal coop_node_entered(node_id: String, node_type: String, is_elite: bool, is_finale: bool, node_seed: int)
signal coop_enemy_turn_synced(enemy_index: int, action: Dictionary)
signal remote_move_step_received(actor_peer: int, target_cell: Vector2i)
signal coop_map_votes_updated(votes: Dictionary)
signal coop_active_peer_synced(next_peer_id: int)
signal coop_initial_hand_weight_synced(peer_id: int, weight: int)
signal coop_ping_received(peer_id: int, cell: Vector2i)
signal coop_revive_received(target_peer: int, reviver_peer: int)
signal coop_player_placed(peer_id: int, cell: Vector2i)
signal coop_placement_done()
signal coop_player_hp_synced(peer_id: int, cur_hp: int, max_hp_val: int, bonus_str: int)
signal coop_player_combat_stats_synced(peer_id: int, stats: Dictionary)
signal coop_victory_synced()
signal coop_full_state_synced(snapshot: Dictionary)
signal coop_ready_peers_updated(ready_peers: Dictionary)

const APP_ID: int = 480 # SpaceWar test AppID
const MAX_PLAYERS: int = 4
const PROTOCOL_VERSION: int = 1
const BUILD_VERSION: String = "0.1.0-coop"
const GAME_ID_TAG: String = "hexcard_infernal_ascent"

var steam_ready: bool = false
var _steam_init_attempted: bool = false
var steam_status_msg: String = "Steam initializes when opening Multiplayer"
var steam_id: int = 0
var steam_name: String = "Soul"

var is_multiplayer: bool = false
var is_host: bool = false
var is_lan: bool = false
var current_lobby_id: int = 0
const LAN_DEFAULT_PORT: int = 24680
var local_character_id: StringName = &"Fallen Sovereign"
var local_venial_sin: int = -1
var active_coop_seed: int = 0
var active_node_id: String = ""
var active_node_type: String = ""
var active_node_is_elite: bool = false
var active_node_is_finale: bool = false
var pending_full_state: Dictionary = {}
var map_votes: Dictionary = {} # peer_id (int) -> node_id (String)
var ready_peers: Dictionary = {} # peer_id (int) -> bool

# peer_id (int) -> { "steam_id": int, "name": String, "character_id": StringName, "ready": bool, "verified": bool }
var roster: Dictionary = {}
var peer_apostate_cards: Dictionary = {} # peer_id (int) -> { "name": String, "specs": Array }
var peer_run_hp: Dictionary = {} # peer_id (int) -> { "hp": int, "max_hp": int, "strength": int }

func _ready() -> void:
	# Steam is lazy-initialized when opening the Multiplayer Lobby so single-player never hooks the overlay.
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _process(_delta: float) -> void:
	if steam_ready and Engine.has_singleton("Steam"):
		var steam := Engine.get_singleton("Steam")
		steam.call("run_callbacks")

func ensure_steam_initialized() -> void:
	if _steam_init_attempted:
		return
	_steam_init_attempted = true
	_init_steam()

func _init_steam() -> void:
	if not Engine.has_singleton("Steam"):
		steam_ready = false
		steam_status_msg = "GodotSteam singleton unavailable (offline mode)."
		return
	var steam := Engine.get_singleton("Steam")
	var init_res: Dictionary = steam.call("steamInitEx", APP_ID)
	if int(init_res.get("status", 1)) != 0:
		steam_ready = false
		steam_status_msg = "Steam not running: %s" % str(init_res.get("verbal", "init failed"))
		steam_status_changed.emit(false, steam_status_msg)
		return
	steam_ready = true
	steam_id = int(steam.call("getSteamID"))
	steam_name = str(steam.call("getPersonaName"))
	steam_status_msg = "Connected as %s (AppID %d)" % [steam_name, APP_ID]

	steam.connect("lobby_created", _on_steam_lobby_created)
	steam.connect("lobby_joined", _on_steam_lobby_joined)
	steam.connect("join_requested", _on_steam_join_requested)
	steam_status_changed.emit(true, steam_status_msg)

func get_card_pool_hash() -> String:
	var ids: Array[StringName] = CardLibrary.get_all_card_ids()
	var strs: Array[String] = []
	for id in ids:
		strs.append(String(id))
	strs.sort()
	return "|".join(strs).sha256_text().substr(0, 16)

func create_friends_only_lobby() -> void:
	ensure_steam_initialized()
	if not steam_ready or not Engine.has_singleton("Steam"):
		steam_status_changed.emit(false, "Start Steam first to create a Friends-Only lobby.")
		return
	var steam := Engine.get_singleton("Steam")
	# LOBBY_TYPE_FRIENDS_ONLY = 1
	steam.call("createLobby", 1, MAX_PLAYERS)

func host_lan(port: int = LAN_DEFAULT_PORT, player_name: String = "") -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		steam_status_changed.emit(false, "LAN Host failed on port %d (err %d)." % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer = true
	is_host = true
	is_lan = true
	current_lobby_id = port
	if player_name != "":
		steam_name = player_name
	elif steam_name == "" or steam_name == "Soul":
		steam_name = "Host"
	roster.clear()
	peer_apostate_cards.clear()
	peer_run_hp.clear()
	roster[1] = {
		"steam_id": 0,
		"name": steam_name,
		"character_id": local_character_id,
		"ready": true,
		"verified": true,
	}
	steam_status_changed.emit(true, "LAN lobby hosted on port %d. Share your local IP!" % port)
	lobby_created_signal.emit(port)
	roster_changed.emit(roster)
	return OK

func join_lan(ip: String = "127.0.0.1", port: int = LAN_DEFAULT_PORT, player_name: String = "") -> Error:
	var clean_ip := ip.strip_edges()
	if clean_ip == "":
		clean_ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, port)
	if err != OK:
		steam_status_changed.emit(false, "LAN Join failed for %s:%d (err %d)." % [clean_ip, port, err])
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer = true
	is_host = false
	is_lan = true
	current_lobby_id = port
	if player_name != "":
		steam_name = player_name
	elif steam_name == "" or steam_name == "Soul":
		steam_name = "Client"
	steam_status_changed.emit(true, "Connecting to LAN host %s:%d..." % [clean_ip, port])
	return OK

func join_lobby_by_id(lobby_id: int) -> void:
	ensure_steam_initialized()
	if lobby_id <= 0 or not steam_ready or not Engine.has_singleton("Steam"):
		return
	var steam := Engine.get_singleton("Steam")
	steam.call("joinLobby", lobby_id)

func open_invite_overlay() -> String:
	if current_lobby_id <= 0:
		return "Host or join a lobby first."
	DisplayServer.clipboard_set(str(current_lobby_id))
	if not steam_ready or not Engine.has_singleton("Steam"):
		return "Lobby ID %d copied! (Steam offline)" % current_lobby_id
	var steam := Engine.get_singleton("Steam")
	var overlay_ok := false
	if steam.has_method("isOverlayEnabled"):
		overlay_ok = bool(steam.call("isOverlayEnabled"))
	steam.call("activateGameOverlayInviteDialog", current_lobby_id)
	if overlay_ok:
		return "Opened Steam Invite overlay! (Lobby ID %d also copied)" % current_lobby_id
	return "Steam Overlay unavailable — Lobby ID %d copied to clipboard! Share it so friends can Join." % current_lobby_id

func get_steam_friends() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not steam_ready or not Engine.has_singleton("Steam"):
		return out
	var steam := Engine.get_singleton("Steam")
	if not steam.has_method("getFriendCount") or not steam.has_method("getFriendByIndex"):
		return out
	# k_EFriendFlagImmediate = 4
	var count := int(steam.call("getFriendCount", 4))
	for i in range(count):
		var fid := int(steam.call("getFriendByIndex", i, 4))
		var fname := str(steam.call("getFriendPersonaName", fid))
		var state := int(steam.call("getFriendPersonaState", fid)) if steam.has_method("getFriendPersonaState") else 0
		# state > 0 means online / away / busy / playing
		if state > 0:
			out.append({"steam_id": fid, "name": fname, "online": true})
	out.sort_custom(func(a, b): return str(a["name"]).to_lower() < str(b["name"]).to_lower())
	return out

func invite_steam_friend(friend_steam_id: int) -> bool:
	if current_lobby_id <= 0 or is_lan or not steam_ready or not Engine.has_singleton("Steam"):
		return false
	var steam := Engine.get_singleton("Steam")
	if steam.has_method("inviteUserToLobby"):
		return bool(steam.call("inviteUserToLobby", current_lobby_id, friend_steam_id))
	return false

func leave_lobby() -> void:
	if current_lobby_id > 0 and steam_ready and Engine.has_singleton("Steam"):
		Engine.get_singleton("Steam").call("leaveLobby", current_lobby_id)
	current_lobby_id = 0
	is_multiplayer = false
	is_host = false
	roster.clear()
	peer_apostate_cards.clear()
	peer_run_hp.clear()
	is_lan = false
	multiplayer.multiplayer_peer = null
	lobby_left_signal.emit()
	roster_changed.emit(roster)

func set_local_character(character_id: StringName) -> void:
	local_character_id = character_id
	if not is_multiplayer:
		return
	if is_host:
		if roster.has(1):
			roster[1]["character_id"] = character_id
			_broadcast_roster()
	else:
		rpc_id(1, "rpc_set_player_info", local_character_id, _is_local_ready())

func set_local_venial_sin(sin_val: int) -> void:
	local_venial_sin = sin_val

func set_local_ready(ready_val: bool) -> void:
	if not is_multiplayer:
		return
	if is_host:
		if roster.has(1):
			roster[1]["ready"] = ready_val
			_broadcast_roster()
	else:
		rpc_id(1, "rpc_set_player_info", local_character_id, ready_val)

func _is_local_ready() -> bool:
	var pid := multiplayer.get_unique_id()
	if roster.has(pid):
		return bool(roster[pid].get("ready", false))
	return false

func get_ordered_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for k in roster.keys():
		ids.append(int(k))
	ids.sort()
	return ids

func get_peer_display_name(peer_id: int) -> String:
	if roster.has(peer_id):
		return str(roster[peer_id].get("name", "Player %d" % peer_id))
	return "Player %d" % peer_id

func get_peer_character_id(peer_id: int) -> String:
	var info: Dictionary = {}
	if roster.has(peer_id):
		info = roster[peer_id]
	elif roster.has(str(peer_id)):
		info = roster[str(peer_id)]
	if not info.is_empty():
		var cid := str(info.get("character_id", ""))
		if cid != "":
			return cid
	if multiplayer.has_multiplayer_peer() and peer_id == multiplayer.get_unique_id():
		return str(local_character_id)
	return "Penitent"

func sync_hazards(hazards_data: Array) -> void:
	if is_multiplayer and is_host:
		rpc_sync_hazards.rpc(hazards_data)

func sync_crumble(collapsed_cells: Array, next_cracking: Vector2i) -> void:
	if is_multiplayer and is_host:
		rpc_sync_crumble.rpc(collapsed_cells, next_cracking)

func sync_map(act_num: int, nodes_data: Array, current_id: String, cleared_ids: Array) -> void:
	if is_multiplayer and is_host:
		rpc_sync_map.rpc(act_num, nodes_data, current_id, cleared_ids)

func request_enter_map_node(node_id: String, node_type: String, is_elite: bool, is_finale: bool) -> void:
	if is_multiplayer and is_host:
		clear_map_votes()
		clear_ready_peers()
		var nseed := randi()
		rpc_enter_map_node.rpc(node_id, node_type, is_elite, is_finale, nseed)

func mark_local_node_done() -> void:
	if not is_multiplayer:
		return
	var my_id := multiplayer.get_unique_id()
	if is_host:
		ready_peers[my_id] = true
		rpc_sync_ready_peers.rpc(ready_peers)
	else:
		rpc_id(1, "rpc_request_node_done")

func clear_ready_peers() -> void:
	ready_peers.clear()
	if is_multiplayer and is_host:
		rpc_sync_ready_peers.rpc(ready_peers)

func are_all_peers_ready() -> bool:
	if not is_multiplayer or roster.is_empty():
		return true
	for pid in roster.keys():
		if not bool(ready_peers.get(int(pid), false)):
			return false
	return true

func get_ready_count() -> int:
	var c := 0
	for pid in roster.keys():
		if bool(ready_peers.get(int(pid), false)):
			c += 1
	return c

func get_unready_other_player_names() -> Array[String]:
	var names: Array[String] = []
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	for pid in roster.keys():
		var ipid := int(pid)
		if ipid == my_id:
			continue
		if not bool(ready_peers.get(ipid, false)):
			names.append(get_peer_display_name(ipid))
	return names

func sync_enemy_turn(enemy_index: int, action: Dictionary) -> void:
	if is_multiplayer and is_host:
		rpc_sync_enemy_turn.rpc(enemy_index, action)

func request_move_step(target_cell: Vector2i) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_move_step.rpc(1, target_cell)
	else:
		rpc_id(1, "rpc_request_move_step", target_cell)

func start_coop_run() -> void:
	if not is_multiplayer or not is_host:
		return
	var seed_val := randi()
	rpc_start_coop_run.rpc(1, seed_val, roster)

func sync_local_player_hp(cur_hp: int, max_hp_val: int, bonus_str: int = 0) -> void:
	if not is_multiplayer:
		return
	var my_pid := 1 if is_host else multiplayer.get_unique_id()
	peer_run_hp[my_pid] = {"hp": cur_hp, "max_hp": max_hp_val, "strength": bonus_str}
	if is_host:
		rpc_sync_player_hp.rpc(1, cur_hp, max_hp_val, bonus_str)
	else:
		rpc_id(1, "rpc_request_sync_player_hp", cur_hp, max_hp_val, bonus_str)

@rpc("any_peer", "reliable")
func rpc_request_sync_player_hp(cur_hp: int, max_hp_val: int, bonus_str: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	var safe_max := maxi(1, max_hp_val)
	var safe_hp := clampi(cur_hp, 0, safe_max)
	peer_run_hp[sender_id] = {"hp": safe_hp, "max_hp": safe_max, "strength": bonus_str}
	rpc_sync_player_hp.rpc(sender_id, safe_hp, safe_max, bonus_str)

@rpc("authority", "call_local", "reliable")
func rpc_sync_player_hp(peer_id: int, cur_hp: int, max_hp_val: int, bonus_str: int) -> void:
	peer_run_hp[peer_id] = {"hp": cur_hp, "max_hp": max_hp_val, "strength": bonus_str}
	coop_player_hp_synced.emit(peer_id, cur_hp, max_hp_val, bonus_str)

func sync_apostate_card(card_name: String, specs: Array) -> void:
	if not is_multiplayer:
		return
	var my_pid := 1 if is_host else multiplayer.get_unique_id()
	peer_apostate_cards[my_pid] = {"name": card_name, "specs": specs.duplicate(true)}
	if is_host:
		rpc_sync_apostate_card.rpc(1, card_name, specs)
	else:
		rpc_id(1, "rpc_request_sync_apostate_card", card_name, specs)

func request_player_placement(cell: Vector2i) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_player_placement.rpc(1, cell)
	else:
		rpc_id(1, "rpc_request_player_placement", cell)

func finish_placement_phase() -> void:
	if is_multiplayer and is_host:
		rpc_sync_placement_done.rpc()

@rpc("any_peer", "reliable")
func rpc_request_player_placement(cell: Vector2i) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	if cell.x >= 0:
		return
	rpc_sync_player_placement.rpc(sender_id, cell)

@rpc("authority", "call_local", "reliable")
func rpc_sync_player_placement(peer_id: int, cell: Vector2i) -> void:
	coop_player_placed.emit(peer_id, cell)

@rpc("authority", "call_local", "reliable")
func rpc_sync_placement_done() -> void:
	coop_placement_done.emit()

func sync_local_player_combat_stats(stats: Dictionary) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_player_combat_stats.rpc(1, stats)
	else:
		rpc_id(1, "rpc_request_sync_player_combat_stats", stats)

@rpc("any_peer", "reliable")
func rpc_request_sync_player_combat_stats(stats: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	rpc_sync_player_combat_stats.rpc(sender_id, stats)

@rpc("authority", "call_local", "reliable")
func rpc_sync_player_combat_stats(peer_id: int, stats: Dictionary) -> void:
	coop_player_combat_stats_synced.emit(peer_id, stats)

func sync_combat_victory() -> void:
	if is_multiplayer and is_host:
		rpc_sync_combat_victory.rpc()

@rpc("authority", "call_local", "reliable")
func rpc_sync_combat_victory() -> void:
	coop_victory_synced.emit()

func request_play_card(card_id: StringName, target_cell: Vector2i, use_alt: bool, actor_ctx: Dictionary = {}) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_board_action.rpc(1, card_id, target_cell, use_alt, actor_ctx)
	else:
		rpc_id(1, "rpc_request_play_card", card_id, target_cell, use_alt, actor_ctx)

func request_end_turn(new_turn_order_value: int = -1) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_end_turn.rpc(1, new_turn_order_value)
	else:
		rpc_id(1, "rpc_request_end_turn", new_turn_order_value)

func request_map_vote(node_id: String) -> void:
	if not is_multiplayer:
		return
	if is_host:
		map_votes[1] = node_id
		rpc_sync_map_votes.rpc(map_votes)
	else:
		rpc_id(1, "rpc_request_map_vote", node_id)

func clear_map_votes() -> void:
	map_votes.clear()
	if is_multiplayer and is_host:
		rpc_sync_map_votes.rpc(map_votes)

func sync_active_peer(next_peer_id: int) -> void:
	if is_multiplayer and is_host:
		rpc_sync_active_peer.rpc(next_peer_id)

func report_initial_hand_weight(weight: int) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_initial_hand_weight.rpc(1, weight)
	else:
		rpc_id(1, "rpc_report_initial_hand_weight", weight)

func send_ping(cell: Vector2i) -> void:
	if not is_multiplayer:
		coop_ping_received.emit(1, cell)
		return
	if is_host:
		rpc_sync_ping.rpc(1, cell)
	else:
		rpc_id(1, "rpc_request_ping", cell)

func request_revive(target_peer: int) -> void:
	if not is_multiplayer:
		return
	if is_host:
		rpc_sync_revive.rpc(target_peer, 1)
	else:
		rpc_id(1, "rpc_request_revive", target_peer)

func sync_full_state(snapshot: Dictionary) -> void:
	if is_multiplayer and is_host:
		rpc_sync_full_state.rpc(snapshot)

# --- Steam callbacks ---

func _on_steam_lobby_created(result: int, lobby_id: int) -> void:
	if result != 1: # Steam.RESULT_OK == 1
		steam_status_changed.emit(false, "Failed to create Steam lobby (code %d)." % result)
		return
	current_lobby_id = lobby_id
	is_host = true
	is_multiplayer = true

	var steam := Engine.get_singleton("Steam")
	steam.call("setLobbyData", lobby_id, "game_id", GAME_ID_TAG)
	steam.call("setLobbyData", lobby_id, "build_version", BUILD_VERSION)
	steam.call("setLobbyData", lobby_id, "host_name", steam_name)
	steam.call("setLobbyData", lobby_id, "mode", "coop")
	steam.call("setLobbyJoinable", lobby_id, true)

	if ClassDB.class_exists("SteamMultiplayerPeer"):
		var peer: Variant = ClassDB.instantiate("SteamMultiplayerPeer")
		var err: int = int(peer.call("create_host", 0))
		if err == OK:
			multiplayer.multiplayer_peer = peer
	roster.clear()
	roster[1] = {
		"steam_id": steam_id,
		"name": steam_name,
		"character_id": local_character_id,
		"ready": true,
		"verified": true,
	}
	lobby_created_signal.emit(lobby_id)
	roster_changed.emit(roster)

func _on_steam_lobby_joined(lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response != 1:
		steam_status_changed.emit(false, "Failed to join lobby (code %d)." % response)
		return
	current_lobby_id = lobby_id
	var steam := Engine.get_singleton("Steam")
	var host_steam_id: int = int(steam.call("getLobbyOwner", lobby_id))
	if host_steam_id == steam_id:
		return # Already initialized as host

	# Quick metadata build check before peer connection
	var host_build := str(steam.call("getLobbyData", lobby_id, "build_version"))
	if host_build != "" and host_build != BUILD_VERSION:
		var msg := "Build mismatch: host '%s' vs local '%s'." % [host_build, BUILD_VERSION]
		handshake_failed.emit(msg)
		leave_lobby()
		return

	is_host = false
	is_multiplayer = true
	if ClassDB.class_exists("SteamMultiplayerPeer"):
		var peer: Variant = ClassDB.instantiate("SteamMultiplayerPeer")
		var err: int = int(peer.call("create_client", host_steam_id, 0))
		if err == OK:
			multiplayer.multiplayer_peer = peer
	lobby_joined_signal.emit(lobby_id)

func _on_steam_join_requested(lobby_id: int, _friend_id: int) -> void:
	join_lobby_by_id(lobby_id)

# --- MultiplayerPeer callbacks ---

func _on_peer_connected(_peer_id: int) -> void:
	pass # Handshake validates and adds the peer to roster

func _on_peer_disconnected(peer_id: int) -> void:
	if is_host and roster.has(peer_id):
		roster.erase(peer_id)
		_broadcast_roster()

func _on_connected_to_server() -> void:
	# Initiate mandatory Build Handshake upon connecting to host
	rpc_id(1, "rpc_handshake_request", PROTOCOL_VERSION, BUILD_VERSION, get_card_pool_hash(), steam_name, local_character_id)

func _on_connection_failed() -> void:
	handshake_failed.emit("Connection to lobby host failed.")
	leave_lobby()

func _on_server_disconnected() -> void:
	handshake_failed.emit("Host disconnected from lobby.")
	leave_lobby()

func _broadcast_roster() -> void:
	rpc_roster_updated.rpc(roster)

# --- Client -> Host Request RPCs (ID-only payloads, never raw file paths) ---

@rpc("any_peer", "reliable")
func rpc_handshake_request(protocol_ver: int, build_ver: String, pool_hash: String, player_name: String, character_id: StringName) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if protocol_ver != PROTOCOL_VERSION:
		rpc_id(sender_id, "rpc_handshake_rejected", "Protocol mismatch (host %d vs client %d)." % [PROTOCOL_VERSION, protocol_ver])
		return
	if build_ver != BUILD_VERSION:
		rpc_id(sender_id, "rpc_handshake_rejected", "Build mismatch (host %s vs client %s)." % [BUILD_VERSION, build_ver])
		return
	if pool_hash != get_card_pool_hash():
		rpc_id(sender_id, "rpc_handshake_rejected", "Card pool mismatch between host and client.")
		return
	if roster.size() >= MAX_PLAYERS:
		rpc_id(sender_id, "rpc_handshake_rejected", "Lobby is full (%d/%d)." % [MAX_PLAYERS, MAX_PLAYERS])
		return

	roster[sender_id] = {
		"steam_id": 0,
		"name": player_name.substr(0, 32),
		"character_id": character_id,
		"ready": false,
		"verified": true,
	}
	rpc_id(sender_id, "rpc_handshake_accepted", roster)
	_broadcast_roster()

@rpc("any_peer", "reliable")
func rpc_set_player_info(character_id: StringName, ready_val: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	roster[sender_id]["character_id"] = character_id
	roster[sender_id]["ready"] = ready_val
	_broadcast_roster()

@rpc("any_peer", "reliable")
func rpc_request_sync_apostate_card(card_name: String, specs: Array) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	var safe_name := card_name.substr(0, 32)
	var safe_specs: Array = specs.slice(0, 12)
	peer_apostate_cards[sender_id] = {"name": safe_name, "specs": safe_specs}
	rpc_sync_apostate_card.rpc(sender_id, safe_name, safe_specs)

@rpc("authority", "call_local", "reliable")
func rpc_sync_apostate_card(peer_id: int, card_name: String, specs: Array) -> void:
	peer_apostate_cards[peer_id] = {"name": card_name, "specs": specs.duplicate(true)}

@rpc("any_peer", "reliable")
func rpc_request_play_card(card_id: StringName, target_cell: Vector2i, use_alt: bool, actor_ctx: Dictionary = {}) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	if card_id != ApostateForge.CARD_ID and CardLibrary.get_card_by_id(card_id) == null:
		return
	rpc_sync_board_action.rpc(sender_id, card_id, target_cell, use_alt, actor_ctx)

@rpc("any_peer", "reliable")
func rpc_request_end_turn(new_turn_order_value: int = -1) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	rpc_sync_end_turn.rpc(sender_id, new_turn_order_value)

@rpc("any_peer", "reliable")
func rpc_request_map_vote(node_id: String) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	map_votes[sender_id] = node_id
	rpc_sync_map_votes.rpc(map_votes)

@rpc("any_peer", "reliable")
func rpc_request_node_done() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	ready_peers[sender_id] = true
	rpc_sync_ready_peers.rpc(ready_peers)

@rpc("any_peer", "reliable")
func rpc_request_move_step(target_cell: Vector2i) -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if not roster.has(sender_id) or not bool(roster[sender_id].get("verified", false)):
		return
	rpc_sync_move_step.rpc(sender_id, target_cell)

# --- Host -> All Authoritative RPCs (default "authority") ---

@rpc("authority", "reliable")
func rpc_handshake_accepted(server_roster: Dictionary) -> void:
	roster = server_roster
	roster_changed.emit(roster)

@rpc("authority", "reliable")
func rpc_handshake_rejected(reason: String) -> void:
	handshake_failed.emit(reason)
	leave_lobby()

@rpc("authority", "call_local", "reliable")
func rpc_roster_updated(server_roster: Dictionary) -> void:
	roster = server_roster
	roster_changed.emit(roster)

@rpc("authority", "call_local", "reliable")
func rpc_start_coop_run(act_number: int, encounter_seed: int, server_roster: Dictionary) -> void:
	roster = server_roster
	peer_run_hp.clear()
	active_coop_seed = encounter_seed
	seed(encounter_seed)
	GameStateNode.reset_run(String(local_character_id), local_venial_sin)
	GameStateNode.current_act = act_number
	coop_run_started.emit(act_number, encounter_seed)
	EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})

@rpc("authority", "call_local", "reliable")
func rpc_sync_board_action(actor_peer: int, card_id: StringName, target_cell: Vector2i, use_alt: bool, actor_ctx: Dictionary = {}) -> void:
	remote_card_play_received.emit(actor_peer, card_id, target_cell, use_alt, actor_ctx)

@rpc("authority", "call_local", "reliable")
func rpc_sync_end_turn(actor_peer: int, turn_order_value: int = -1) -> void:
	remote_end_turn_received.emit(actor_peer, turn_order_value)

@rpc("authority", "call_local", "reliable")
func rpc_sync_map_votes(votes: Dictionary) -> void:
	map_votes = votes
	coop_map_votes_updated.emit(votes)

@rpc("authority", "call_local", "reliable")
func rpc_sync_active_peer(next_peer_id: int) -> void:
	coop_active_peer_synced.emit(next_peer_id)

@rpc("any_peer", "reliable")
func rpc_report_initial_hand_weight(weight: int) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		sender_id = 1
	rpc_sync_initial_hand_weight.rpc(sender_id, maxi(0, weight))

@rpc("authority", "call_local", "reliable")
func rpc_sync_initial_hand_weight(peer_id: int, weight: int) -> void:
	coop_initial_hand_weight_synced.emit(peer_id, weight)

@rpc("any_peer", "reliable")
func rpc_request_ping(cell: Vector2i) -> void:
	if not is_host:
		return
	var sid := multiplayer.get_remote_sender_id()
	rpc_sync_ping.rpc(sid if sid > 0 else 1, cell)

@rpc("authority", "call_local", "reliable")
func rpc_sync_ping(peer_id: int, cell: Vector2i) -> void:
	coop_ping_received.emit(peer_id, cell)

@rpc("any_peer", "reliable")
func rpc_request_revive(target_peer: int) -> void:
	if not is_host:
		return
	var sid := multiplayer.get_remote_sender_id()
	rpc_sync_revive.rpc(target_peer, sid if sid > 0 else 1)

@rpc("authority", "call_local", "reliable")
func rpc_sync_revive(target_peer: int, reviver_peer: int) -> void:
	coop_revive_received.emit(target_peer, reviver_peer)

@rpc("authority", "call_local", "reliable")
func rpc_sync_full_state(snapshot: Dictionary) -> void:
	coop_full_state_synced.emit(snapshot)

@rpc("authority", "call_local", "reliable")
func rpc_sync_hazards(hazards_data: Array) -> void:
	coop_hazards_synced.emit(hazards_data)

@rpc("authority", "call_remote", "reliable")
func rpc_sync_crumble(collapsed_cells: Array, next_cracking: Vector2i) -> void:
	coop_crumble_synced.emit(collapsed_cells, next_cracking)

@rpc("authority", "call_local", "reliable")
func rpc_sync_map(act_num: int, nodes_data: Array, current_id: String, cleared_ids: Array) -> void:
	coop_map_synced.emit(act_num, nodes_data, current_id, cleared_ids)

@rpc("authority", "call_local", "reliable")
func rpc_enter_map_node(node_id: String, node_type: String, is_elite: bool, is_finale: bool, node_seed: int = 0) -> void:
	active_coop_seed = node_seed
	active_node_id = node_id
	active_node_type = node_type
	active_node_is_elite = is_elite
	active_node_is_finale = is_finale
	coop_node_entered.emit(node_id, node_type, is_elite, is_finale, node_seed)

@rpc("authority", "call_local", "reliable")
func rpc_sync_ready_peers(peers_dict: Dictionary) -> void:
	ready_peers = peers_dict
	coop_ready_peers_updated.emit(ready_peers)

@rpc("authority", "call_local", "reliable")
func rpc_sync_enemy_turn(enemy_index: int, action: Dictionary) -> void:
	coop_enemy_turn_synced.emit(enemy_index, action)

@rpc("authority", "call_local", "reliable")
func rpc_sync_move_step(actor_peer: int, target_cell: Vector2i) -> void:
	remote_move_step_received.emit(actor_peer, target_cell)
