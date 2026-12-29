extends Node

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_SP_PATH := "user://save_sp.json"
const SAVE_MP_PATH := "user://save_mp.json"

var sfx_volume: float = 0.85
var music_volume: float = 0.70
# 0 = Borderless Fullscreen, 1 = Exclusive Fullscreen, 2 = Windowed
var display_mode: int = 0
var has_launched_before: bool = false

var _menu_layer: CanvasLayer = null
var _disp_opt: OptionButton = null

func _ready() -> void:
	_load_settings()
	apply_audio_settings()
	apply_display_settings()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F10:
			toggle_pause_menu()
		elif event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed):
			toggle_fullscreen()
			get_viewport().set_input_as_handled()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.70)), 0.0, 1.0)
	display_mode = clampi(int(cfg.get_value("display", "mode", 0)), 0, 2)
	has_launched_before = bool(cfg.get_value("onboarding", "has_launched_before", false))

func is_first_launch() -> bool:
	return not has_launched_before and not has_save(false) and not has_save(true)

func mark_first_launch_seen() -> void:
	if has_launched_before:
		return
	has_launched_before = true
	save_settings()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("display", "mode", display_mode)
	cfg.set_value("onboarding", "has_launched_before", has_launched_before)
	cfg.save(SETTINGS_PATH)

func toggle_fullscreen() -> void:
	display_mode = 2 if display_mode != 2 else 0
	apply_display_settings()
	save_settings()
	if _disp_opt != null and is_instance_valid(_disp_opt):
		_disp_opt.select(display_mode)

func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	match display_mode:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var screen := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			var target_w := mini(int(usable.size.x * 0.88), 1600)
			var target_h := int(round(float(target_w) * 1020.0 / 1980.0))
			if target_h > int(usable.size.y * 0.88):
				target_h = int(usable.size.y * 0.88)
				target_w = int(round(float(target_h) * 1980.0 / 1020.0))
			var target_size := Vector2i(maxi(640, target_w), maxi(360, target_h))
			DisplayServer.window_set_size(target_size)
			var pos := usable.position + (usable.size - target_size) / 2
			DisplayServer.window_set_position(pos)

func apply_audio_settings() -> void:
	var sfx_db := -80.0 if sfx_volume <= 0.01 else linear_to_db(sfx_volume)
	var mus_db := -80.0 if music_volume <= 0.01 else linear_to_db(music_volume)
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, sfx_db)
	var mus_idx := AudioServer.get_bus_index("Music")
	if mus_idx >= 0:
		AudioServer.set_bus_volume_db(mus_idx, mus_db)

func _save_path(is_mp: bool) -> String:
	return SAVE_MP_PATH if is_mp else SAVE_SP_PATH

func has_save(is_mp: bool = false) -> bool:
	return FileAccess.file_exists(_save_path(is_mp))

func get_save_player_count(is_mp: bool = true) -> int:
	var path := _save_path(is_mp)
	if not FileAccess.file_exists(path):
		return 0
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return int(parsed.get("player_count", 1))
	return 0

func delete_save(is_mp: bool = false) -> void:
	var path := _save_path(is_mp)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func save_run(is_mp: bool = false) -> bool:
	var deck_ids: Array = []
	for c in GameStateNode.deck:
		if c != null:
			deck_ids.append(String(c.get_effective_id()))
	var relic_ids: Array = []
	for r in GameStateNode.relics:
		relic_ids.append(String(r))
	var virtue_ids: Array = []
	for v in GameStateNode.virtues:
		virtue_ids.append(String(v))
	var used_evs: Array = []
	for ev in GameStateNode.used_event_ids:
		used_evs.append(String(ev))
	var used_encs: Array = []
	for eid in GameStateNode.used_encounter_ids:
		used_encs.append(str(eid))
	var cleared_ids: Array = []
	for cid in GameStateNode.map_cleared_ids:
		cleared_ids.append(String(cid))

	var data := {
		"version": 1,
		"is_mp": is_mp,
		"player_count": maxi(1, NetworkManager.roster.size()) if is_mp else 1,
		"character": GameStateNode.selected_character_name,
		"venial_sin": GameStateNode.venial_sin,
		"unlocked_draft_sins": GameStateNode.unlocked_draft_sins.duplicate(),
		"story_flags": GameStateNode.story_flags.duplicate(),
		"current_hp": GameStateNode.current_hp,
		"max_hp": GameStateNode.max_hp,
		"souls": GameStateNode.souls,
		"corruption": GameStateNode.corruption,
		"bonus_strength": GameStateNode.bonus_strength,
		"base_turn_weight": GameStateNode.base_turn_weight,
		"current_act": GameStateNode.current_act,
		"active_node_name": GameStateNode.active_node_name,
		"map_current_id": GameStateNode.map_current_id,
		"map_cleared_ids": cleared_ids,
		"deck_ids": deck_ids,
		"relics": relic_ids,
		"virtues": virtue_ids,
		"used_event_ids": used_evs,
		"used_encounter_ids": used_encs,
		"apostate_crafted": GameStateNode.apostate_crafted,
		"apostate_card_name": GameStateNode.apostate_card_name,
		"apostate_card_specs": GameStateNode.apostate_card_specs,
		"apostate_upgrade_count": GameStateNode.apostate_upgrade_count,
		"run_stats": GameStateNode.run_stats,
	}

	var f := FileAccess.open(_save_path(is_mp), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true

func load_run(is_mp: bool = false) -> bool:
	var path := _save_path(is_mp)
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return false
	var data: Dictionary = parsed

	GameStateNode.reset_run(str(data.get("character", "Fallen Sovereign")), int(data.get("venial_sin", -1)))
	GameStateNode.unlocked_draft_sins.clear()
	for us in data.get("unlocked_draft_sins", []):
		GameStateNode.unlocked_draft_sins.append(int(us))
	GameStateNode.story_flags.clear()
	var sf = data.get("story_flags", {})
	if sf is Dictionary:
		for fk in sf.keys():
			GameStateNode.story_flags[str(fk)] = bool(sf[fk])
	GameStateNode.current_hp = int(data.get("current_hp", GameStateNode.max_hp))
	GameStateNode.max_hp = int(data.get("max_hp", GameStateNode.max_hp))
	GameStateNode.souls = int(data.get("souls", GameStateNode.souls))
	GameStateNode.corruption = int(data.get("corruption", 0))
	GameStateNode.bonus_strength = int(data.get("bonus_strength", 0))
	GameStateNode.base_turn_weight = int(data.get("base_turn_weight", GameStateNode.base_turn_weight))
	GameStateNode.current_act = int(data.get("current_act", 1))
	GameStateNode.active_node_name = str(data.get("active_node_name", ""))
	GameStateNode.map_current_id = str(data.get("map_current_id", ""))
	GameStateNode.map_cleared_ids.clear()
	for cid in data.get("map_cleared_ids", []):
		GameStateNode.map_cleared_ids.append(str(cid))

	GameStateNode.apostate_crafted = bool(data.get("apostate_crafted", false))
	GameStateNode.apostate_card_name = str(data.get("apostate_card_name", "Apocrypha"))
	GameStateNode.apostate_card_specs.clear()
	for sp in data.get("apostate_card_specs", []):
		if sp is Dictionary:
			GameStateNode.apostate_card_specs.append(sp)
	GameStateNode.apostate_upgrade_count = int(data.get("apostate_upgrade_count", 0))

	var loaded_deck: Array[Card] = []
	for cid_raw in data.get("deck_ids", []):
		var cid := StringName(str(cid_raw))
		if cid == ApostateForge.CARD_ID and GameStateNode.apostate_crafted:
			loaded_deck.append(ApostateForge.build_card(GameStateNode.apostate_card_specs, GameStateNode.apostate_card_name))
		else:
			var card := CardLibrary.get_card_by_id(cid)
			if card != null:
				loaded_deck.append(card)
	if not loaded_deck.is_empty():
		GameStateNode.deck = loaded_deck

	GameStateNode.relics.clear()
	for r in data.get("relics", []):
		GameStateNode.relics.append(StringName(str(r)))
	GameStateNode.virtues.clear()
	for v in data.get("virtues", []):
		GameStateNode.virtues.append(StringName(str(v)))
	GameStateNode.used_event_ids.clear()
	for ev in data.get("used_event_ids", []):
		GameStateNode.used_event_ids.append(StringName(str(ev)))
	GameStateNode.used_encounter_ids.clear()
	for eid in data.get("used_encounter_ids", []):
		GameStateNode.used_encounter_ids.append(str(eid))
	if data.get("run_stats", null) is Dictionary:
		GameStateNode.run_stats = data["run_stats"]
	GameStateNode.run_active = true
	return true

func toggle_pause_menu() -> void:
	if _menu_layer != null and is_instance_valid(_menu_layer):
		_menu_layer.queue_free()
		_menu_layer = null
		return
	open_pause_menu()

func open_pause_menu(settings_only: bool = false) -> void:
	if _menu_layer != null and is_instance_valid(_menu_layer):
		_menu_layer.queue_free()
		_menu_layer = null

	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 40
	add_child(_menu_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.80)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu_layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(460, 360)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"TitleLabel"
	hdr.text = "SETTINGS" if settings_only else "MENU  (F10)"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(1.0, 0.88, 0.45)
	vb.add_child(hdr)

	var status_lbl := Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.modulate = Color(0.65, 0.96, 0.72)
	vb.add_child(status_lbl)

	# Volume sliders
	var sfx_lbl := Label.new()
	sfx_lbl.text = "Effects Volume: %d%%" % roundi(sfx_volume * 100.0)
	vb.add_child(sfx_lbl)

	var sfx_sl := HSlider.new()
	sfx_sl.min_value = 0.0
	sfx_sl.max_value = 1.0
	sfx_sl.step = 0.05
	sfx_sl.value = sfx_volume
	sfx_sl.value_changed.connect(func(v: float):
		sfx_volume = v
		sfx_lbl.text = "Effects Volume: %d%%" % roundi(v * 100.0)
		apply_audio_settings()
		save_settings()
	)
	vb.add_child(sfx_sl)

	var mus_lbl := Label.new()
	mus_lbl.text = "Music Volume: %d%%" % roundi(music_volume * 100.0)
	vb.add_child(mus_lbl)

	var mus_sl := HSlider.new()
	mus_sl.min_value = 0.0
	mus_sl.max_value = 1.0
	mus_sl.step = 0.05
	mus_sl.value = music_volume
	mus_sl.value_changed.connect(func(v: float):
		music_volume = v
		mus_lbl.text = "Music Volume: %d%%" % roundi(v * 100.0)
		apply_audio_settings()
		save_settings()
	)
	vb.add_child(mus_sl)

	var disp_row := HBoxContainer.new()
	disp_row.add_theme_constant_override("separation", 10)
	vb.add_child(disp_row)

	var disp_lbl := Label.new()
	disp_lbl.text = "Display Mode (F11):"
	disp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	disp_row.add_child(disp_lbl)

	var disp_opt := OptionButton.new()
	_disp_opt = disp_opt
	disp_opt.add_item("Borderless Fullscreen", 0)
	disp_opt.add_item("Exclusive Fullscreen", 1)
	disp_opt.add_item("Windowed", 2)
	disp_opt.select(display_mode)
	disp_opt.custom_minimum_size = Vector2(210, 34)
	disp_opt.item_selected.connect(func(idx: int):
		display_mode = clampi(idx, 0, 2)
		apply_display_settings()
		save_settings()
	)
	disp_row.add_child(disp_opt)

	if settings_only:
		var upd_btn := Button.new()
		upd_btn.theme_type_variation = &"SecondaryButton"
		upd_btn.text = "Check for Updates (v%s)" % UpdateManager.get_current_version()
		upd_btn.custom_minimum_size = Vector2(0, 42)
		var on_up_to_date := func(v: String):
			if is_instance_valid(status_lbl):
				status_lbl.modulate = Color(0.65, 0.96, 0.72)
				status_lbl.text = "Up to date (v%s)." % v
		var on_fail := func(msg: String):
			if is_instance_valid(status_lbl):
				status_lbl.modulate = Color(1.0, 0.56, 0.50)
				status_lbl.text = msg
		UpdateManager.up_to_date.connect(on_up_to_date, CONNECT_ONE_SHOT)
		UpdateManager.check_failed.connect(on_fail, CONNECT_ONE_SHOT)
		upd_btn.pressed.connect(func():
			status_lbl.modulate = Color(0.86, 0.90, 1.0)
			status_lbl.text = "Checking GitHub..."
			UpdateManager.check_for_updates(true)
		)
		vb.add_child(upd_btn)

	if not settings_only:
		var save_btn := Button.new()
		save_btn.theme_type_variation = &"SecondaryButton"
		save_btn.text = "Save Run"
		save_btn.custom_minimum_size = Vector2(0, 42)
		save_btn.pressed.connect(func():
			var ok := save_run(NetworkManager.is_multiplayer)
			status_lbl.text = "Run saved!" if ok else "Failed to save run."
		)
		vb.add_child(save_btn)

		var surr_btn := Button.new()
		surr_btn.theme_type_variation = &"SecondaryButton"
		surr_btn.text = "Surrender Run"
		surr_btn.custom_minimum_size = Vector2(0, 42)
		surr_btn.modulate = Color(1.0, 0.55, 0.50)
		surr_btn.pressed.connect(func():
			delete_save(NetworkManager.is_multiplayer)
			GameStateNode.set_run_outcome(false, "Surrendered")
			toggle_pause_menu()
			EventBus.scene_change_requested.emit(Main.SCENES.RUN_OVERVIEW, {})
		)
		vb.add_child(surr_btn)

		var title_btn := Button.new()
		title_btn.theme_type_variation = &"SecondaryButton"
		title_btn.text = "Back to Title"
		title_btn.custom_minimum_size = Vector2(0, 42)
		var title_armed := [false]
		title_btn.pressed.connect(func():
			if GameStateNode.run_active and not title_armed[0]:
				title_armed[0] = true
				title_btn.text = "Confirm: Back to Title?"
				title_btn.modulate = Color(1.0, 0.78, 0.35)
				status_lbl.modulate = Color(1.0, 0.78, 0.35)
				status_lbl.text = "Unsaved progress will be lost. Click again to confirm."
				return
			toggle_pause_menu()
			EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {})
		)
		vb.add_child(title_btn)

	var close_btn := Button.new()
	close_btn.theme_type_variation = &"AccentButton"
	close_btn.text = "Close" if settings_only else "Resume"
	close_btn.custom_minimum_size = Vector2(0, 44)
	close_btn.pressed.connect(func(): toggle_pause_menu())
	vb.add_child(close_btn)
