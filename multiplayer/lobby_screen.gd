extends Control

@onready var status_label: Label = %StatusLabel
@onready var lobby_id_label: Label = %LobbyIdLabel
@onready var join_id_edit: LineEdit = %JoinIdEdit
@onready var create_btn: Button = %CreateButton
@onready var join_btn: Button = %JoinButton
@onready var invite_btn: Button = %InviteButton
@onready var ready_btn: Button = %ReadyButton
@onready var start_btn: Button = %StartButton
@onready var leave_btn: Button = %LeaveButton
@onready var back_btn: Button = %BackButton
@onready var char_opt: OptionButton = %CharacterOption
@onready var roster_list: VBoxContainer = %RosterList

const CHAR_IDS: Array[StringName] = [
	&"Velvet Dancer",
	&"Hollow Maw",
	&"Cinder Zealot",
	&"Mirror Thief",
	&"Gilded Broker",
	&"Iron Sleeper",
	&"Fallen Sovereign",
	&"Apostate",
]
var venial_opt: OptionButton = null
var _is_ready: bool = false

func _ready() -> void:
	NetworkManager.ensure_steam_initialized()
	for cid in CHAR_IDS:
		char_opt.add_item(String(cid))
	var init_idx := CHAR_IDS.find(NetworkManager.local_character_id)
	if init_idx >= 0:
		char_opt.select(init_idx)
	else:
		NetworkManager.local_character_id = CHAR_IDS[0]
		char_opt.select(0)
	# Secondary (Venial) Sin dropdown right next to character picker
	if char_opt.get_parent() != null:
		venial_opt = OptionButton.new()
		venial_opt.custom_minimum_size = Vector2(210, 0)
		venial_opt.tooltip_text = "Venial Sin: second Sin whose cards appear in your combat draft rewards."
		char_opt.get_parent().add_child(venial_opt)
		venial_opt.item_selected.connect(func(i: int):
			NetworkManager.set_local_venial_sin(int(venial_opt.get_item_id(i)))
		)
	_rebuild_venial_options()
	char_opt.item_selected.connect(func(i: int):
		NetworkManager.set_local_character(CHAR_IDS[i])
		_rebuild_venial_options()
	)

	create_btn.pressed.connect(func(): NetworkManager.create_friends_only_lobby())
	join_btn.pressed.connect(func():
		var lid := join_id_edit.text.strip_edges().to_int()
		if lid > 0:
			NetworkManager.join_lobby_by_id(lid)
	)
	invite_btn.pressed.connect(func():
		var msg := NetworkManager.open_invite_overlay()
		if status_label != null:
			status_label.text = msg
		if "unavailable" in msg.to_lower() and not NetworkManager.is_lan:
			_open_steam_friend_invite_popup()
	)
	ready_btn.pressed.connect(func():
		_is_ready = not _is_ready
		ready_btn.text = "Unready" if _is_ready else "Ready"
		NetworkManager.set_local_ready(_is_ready)
	)
	start_btn.pressed.connect(func(): NetworkManager.start_coop_run())
	# Compact Local Network (LAN / ENet) controls for Steam-free testing & LAN play
	var lan_row := HBoxContainer.new()
	lan_row.add_theme_constant_override("separation", 8)
	var lan_ip_edit := LineEdit.new()
	lan_ip_edit.text = "127.0.0.1"
	lan_ip_edit.placeholder_text = "LAN IP (127.0.0.1)"
	lan_ip_edit.custom_minimum_size = Vector2(180, 0)
	lan_row.add_child(lan_ip_edit)
	var host_lan_btn := Button.new()
	host_lan_btn.theme_type_variation = &"SecondaryButton"
	host_lan_btn.text = "Host LAN"
	host_lan_btn.pressed.connect(func():
		NetworkManager.host_lan(NetworkManager.LAN_DEFAULT_PORT)
		_refresh_ui()
	)
	lan_row.add_child(host_lan_btn)
	var join_lan_btn := Button.new()
	join_lan_btn.theme_type_variation = &"SecondaryButton"
	join_lan_btn.text = "Join LAN"
	join_lan_btn.pressed.connect(func():
		NetworkManager.join_lan(lan_ip_edit.text, NetworkManager.LAN_DEFAULT_PORT)
		_refresh_ui()
	)
	lan_row.add_child(join_lan_btn)
	if start_btn.get_parent() != null:
		start_btn.get_parent().add_child(lan_row)
	if SaveManager.has_save(true):
		var load_mp_btn := Button.new()
		load_mp_btn.theme_type_variation = &"SecondaryButton"
		load_mp_btn.text = "Load Saved Co-op (%dP)" % SaveManager.get_save_player_count(true)
		load_mp_btn.pressed.connect(func():
			if not NetworkManager.is_host:
				status_label.text = "Only the host can load a saved co-op run."
				return
			var need := SaveManager.get_save_player_count(true)
			var have := NetworkManager.roster.size()
			if need != have:
				status_label.text = "Saved run requires %d players (lobby has %d)." % [need, have]
				return
			if SaveManager.load_run(true):
				NetworkManager.start_coop_run()
		)
		if start_btn.get_parent() != null:
			start_btn.get_parent().add_child(load_mp_btn)
	leave_btn.pressed.connect(func(): NetworkManager.leave_lobby())
	back_btn.pressed.connect(func():
		if NetworkManager.is_multiplayer:
			NetworkManager.leave_lobby()
		EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {})
	)

	NetworkManager.steam_status_changed.connect(func(_ok: bool, msg: String): status_label.text = msg)
	NetworkManager.lobby_created_signal.connect(func(_id: int): _refresh_ui())
	NetworkManager.lobby_joined_signal.connect(func(_id: int): _refresh_ui())
	NetworkManager.lobby_left_signal.connect(func(): _is_ready = false; _refresh_ui())
	NetworkManager.roster_changed.connect(func(_r: Dictionary): _refresh_ui())
	NetworkManager.handshake_failed.connect(func(reason: String): status_label.text = "Handshake Error: " + reason)

	status_label.text = NetworkManager.steam_status_msg
	_refresh_ui()

func _open_steam_friend_invite_popup() -> void:
	var friends := NetworkManager.get_steam_friends()
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.03, 0.78)
	overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(460, 420)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "INVITE STEAM FRIENDS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)

	var sub := Label.new()
	sub.theme_type_variation = &"MutedLabel"
	sub.text = "Direct invite (bypasses Steam Overlay). Lobby ID %d also copied." % NetworkManager.current_lobby_id
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(sub)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(420, 260)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	if friends.is_empty():
		var empty := Label.new()
		empty.text = "No online Steam friends found."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		list.add_child(empty)
	else:
		for f in friends:
			var row := HBoxContainer.new()
			list.add_child(row)
			var nm := Label.new()
			nm.text = str(f["name"])
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nm.add_theme_font_size_override("font_size", 18)
			row.add_child(nm)
			var inv := Button.new()
			inv.theme_type_variation = &"AccentButton"
			inv.text = "Invite"
			inv.custom_minimum_size = Vector2(100, 36)
			var fid: int = int(f["steam_id"])
			var fname: String = str(f["name"])
			inv.pressed.connect(func():
				if NetworkManager.invite_steam_friend(fid):
					inv.text = "Sent!"
					inv.disabled = true
					if status_label != null:
						status_label.text = "Sent Steam lobby invite to %s!" % fname
				else:
					inv.text = "Failed"
			)
			row.add_child(inv)

	var close_btn := Button.new()
	close_btn.theme_type_variation = &"SecondaryButton"
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): overlay.queue_free())
	vb.add_child(close_btn)

func _rebuild_venial_options() -> void:
	if venial_opt == null:
		return
	venial_opt.clear()
	var prim := GameStateNode.get_primary_sin_for_character(String(NetworkManager.local_character_id))
	if prim < 0:
		venial_opt.add_item("Venial: All Sins", -1)
		venial_opt.disabled = true
		NetworkManager.set_local_venial_sin(-1)
		return
	venial_opt.disabled = false
	for s in [Card.Sin.LUST, Card.Sin.GLUTTONY, Card.Sin.WRATH, Card.Sin.ENVY, Card.Sin.GREED, Card.Sin.SLOTH, Card.Sin.PRIDE]:
		if s == prim:
			continue
		venial_opt.add_item("Venial: " + str(Card.SIN_NAMES.get(s, "Sin")), int(s))
	venial_opt.select(0)
	NetworkManager.set_local_venial_sin(int(venial_opt.get_item_id(0)))

func _refresh_ui() -> void:
	var in_lobby := NetworkManager.current_lobby_id > 0
	lobby_id_label.text = ("Lobby ID: %d (Friends-Only, max %d)  •  Build %s" % [NetworkManager.current_lobby_id, NetworkManager.MAX_PLAYERS, NetworkManager.BUILD_VERSION]) if in_lobby else ("Not in a lobby  •  AppID %d (SpaceWar)  •  Build %s" % [NetworkManager.APP_ID, NetworkManager.BUILD_VERSION])

	create_btn.disabled = in_lobby or not NetworkManager.steam_ready
	join_btn.disabled = in_lobby or not NetworkManager.steam_ready
	invite_btn.disabled = not in_lobby
	ready_btn.disabled = not in_lobby or NetworkManager.is_host
	leave_btn.disabled = not in_lobby
	start_btn.disabled = not (in_lobby and NetworkManager.is_host)

	for c in roster_list.get_children():
		c.queue_free()
	for pid in NetworkManager.roster.keys():
		var info: Dictionary = NetworkManager.roster[pid]
		var lbl := Label.new()
		var host_tag := " [HOST]" if int(pid) == 1 else ""
		var rdy_tag := "  •  READY" if bool(info.get("ready", false)) else "  •  Waiting..."
		lbl.text = "%s%s  (%s)%s" % [info.get("name", "Player"), host_tag, String(info.get("character_id", &"Penitent")), rdy_tag]
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.modulate = Color(1.0, 0.88, 0.45) if int(pid) == 1 else Color(0.92, 0.90, 0.86)
		roster_list.add_child(lbl)
