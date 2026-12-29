extends Control

signal peek_closed

const _RelicLib = preload("res://main_game/data/relic_library.gd")
const _EventLib = preload("res://main_game/data/event_library.gd")
const MoralMeter = preload("res://main_game/gui_elements/moral_meter.gd")

@export var levels: Array[Level]
var player: Player
var peek_only: bool = false

@onready var title_label: Label = $TopBar/HBox/Title
@onready var status_label: Label = %StatusLabel
@onready var detail_label: Label = %DetailLabel
@onready var deck_btn: Button = %DeckButton
@onready var title_btn: Button = %TitleButton
@onready var map_canvas: Control = %MapCanvas

var overlay_layer: CanvasLayer = null
var overlay_panel: PanelContainer = null
var act_nodes: Array[Dictionary] = []
var moral_meter: Control = null

func _ready():
	if peek_only:
		deck_btn.visible = false
		title_btn.text = "Return to Combat"
		title_btn.custom_minimum_size = Vector2(200, 44)
		title_btn.theme_type_variation = &"AccentButton"
		title_btn.pressed.connect(func(): peek_closed.emit())
	else:
		deck_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.DECK, {}))
		title_btn.pressed.connect(func(): SaveManager.open_pause_menu(false))

	var top_hbox := get_node_or_null("TopBar/HBox") as HBoxContainer
	if top_hbox != null:
		moral_meter = MoralMeter.new()
		top_hbox.add_child(moral_meter)
		top_hbox.move_child(moral_meter, deck_btn.get_index())

	if ResourceLoader.exists("res://assets/backgrounds/act_map_bg.jpg"):
		var bg_tex := load("res://assets/backgrounds/act_map_bg.jpg") as Texture2D
		var bg_node := get_node_or_null("Background") as TextureRect
		if bg_tex != null and bg_node != null:
			bg_node.texture = bg_tex
			bg_node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg_node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg_node.modulate = Color(0.84, 0.80, 0.86, 1.0)

	if levels.is_empty():
		levels = GameStateNode.levels

	if NetworkManager.is_multiplayer:
		NetworkManager.coop_map_synced.connect(_on_coop_map_synced)
		NetworkManager.coop_node_entered.connect(_on_coop_node_entered)
		NetworkManager.coop_map_votes_updated.connect(_on_coop_map_votes_updated)
		NetworkManager.coop_ready_peers_updated.connect(_on_coop_ready_peers_updated)

	_build_act_graph()
	_refresh_status()
	_build_map_nodes()

func _exit_tree() -> void:
	if NetworkManager.coop_map_synced.is_connected(_on_coop_map_synced):
		NetworkManager.coop_map_synced.disconnect(_on_coop_map_synced)
	if NetworkManager.coop_node_entered.is_connected(_on_coop_node_entered):
		NetworkManager.coop_node_entered.disconnect(_on_coop_node_entered)
	if NetworkManager.coop_map_votes_updated.is_connected(_on_coop_map_votes_updated):
		NetworkManager.coop_map_votes_updated.disconnect(_on_coop_map_votes_updated)
	if NetworkManager.coop_ready_peers_updated.is_connected(_on_coop_ready_peers_updated):
		NetworkManager.coop_ready_peers_updated.disconnect(_on_coop_ready_peers_updated)

func _on_coop_ready_peers_updated(_peers: Dictionary) -> void:
	_refresh_status()

func _on_coop_map_votes_updated(_votes: Dictionary) -> void:
	_build_map_nodes()

func _on_coop_map_synced(act_num: int, nodes_data: Array, current_id: String, cleared_ids: Array) -> void:
	var typed_nodes: Array[Dictionary] = []
	for nd in nodes_data:
		if nd is Dictionary:
			typed_nodes.append(nd)
	GameStateNode.act_map_act = act_num
	GameStateNode.act_map_nodes = typed_nodes
	GameStateNode.map_current_id = current_id
	var typed_cleared: Array[String] = []
	for cid in cleared_ids:
		typed_cleared.append(str(cid))
	GameStateNode.map_cleared_ids = typed_cleared
	act_nodes = typed_nodes
	_refresh_status()
	_build_map_nodes()

func _on_coop_node_entered(node_id: String, node_type: String, is_elite: bool, is_finale: bool, node_seed: int = 0) -> void:
	if node_seed != 0:
		seed(node_seed)
	GameStateNode.active_node_name = node_id
	match node_type:
		"event":
			_open_event_overlay(node_id)
		"shop":
			_open_shop_overlay(node_id)
		_:
			_start_combat_node(is_elite, is_finale)

func _current_act_level() -> Level:
	var idx := clampi(GameStateNode.current_act - 1, 0, levels.size() - 1)
	return levels[idx] if levels.size() > 0 else null

func _build_act_graph() -> void:
	var lvl := _current_act_level()
	var act_num := lvl.act_number if lvl != null else 1
	var sin_name: String = Card.SIN_NAMES.get(lvl.sin_type, "Hell") if lvl != null else "Hell"
	var demon := lvl.demon_name if lvl != null else "Demon"
	var is_final_act := (act_num >= 3)
	var act_hdr := "SECRET ACT 4" if act_num >= 4 else ("ACT %d OF 3" % act_num)
	title_label.text = "%s  •  %s (%s)  —  Boss: %s" % [act_hdr, lvl.level_name if lvl != null else "Infernal Layer", sin_name, demon]
	if lvl != null and lvl.description != "":
		detail_label.text = "Act Boss: %s — %s" % [demon, lvl.description]

	if GameStateNode.act_map_act == act_num and GameStateNode.act_map_nodes.size() > 0:
		act_nodes = GameStateNode.act_map_nodes
		return

	act_nodes = _generate_procedural_act_map(act_num, demon, is_final_act, lvl.description if lvl != null else "")
	GameStateNode.act_map_nodes = act_nodes
	GameStateNode.act_map_act = act_num
	if NetworkManager.is_multiplayer and NetworkManager.is_host:
		NetworkManager.sync_map(act_num, act_nodes, GameStateNode.map_current_id, GameStateNode.map_cleared_ids)

func _generate_procedural_act_map(act_num: int, demon: String, is_final_act: bool, boss_gimmick: String = "") -> Array[Dictionary]:
	# 7 columns: Col 0 (1 start), Cols 1-5 (2..4 nodes each), Col 6 (1 finale)
	const COL_X: Array[float] = [160.0, 420.0, 680.0, 940.0, 1200.0, 1460.0, 1740.0]
	const MIN_Y: float = 135.0
	const MAX_Y: float = 655.0

	var columns: Array = []
	var all_nodes: Array[Dictionary] = []

	for col in range(COL_X.size()):
		var col_nodes: Array[Dictionary] = []
		var count: int = 1
		if col == 0 or col == COL_X.size() - 1:
			count = 1
		elif col == 1:
			count = 2 # Single start node has at most 2 outgoing edges
		elif col == 5:
			count = randi_range(2, 3)
		else:
			count = randi_range(3, 4)

		for row in range(count):
			var y: float = (MIN_Y + MAX_Y) * 0.5 if count == 1 else lerpf(MIN_Y, MAX_Y, float(row) / float(count - 1))
			var jitter_y: float = 0.0 if count == 1 else randf_range(-16.0, 16.0)
			var pos := Vector2(COL_X[col], clampf(y + jitter_y, MIN_Y, MAX_Y))

			var node_id := "c%d_r%d" % [col, row]
			var node_type := "combat"
			var is_elite := false
			var is_finale := false
			var title := ""
			var desc := "Standard combat encounter."

			if col == 0:
				node_id = "c0_fight"
				desc = "Opening encounter in Act %d." % act_num
			elif col == COL_X.size() - 1:
				node_id = "act_finale"
				is_finale = true
				title = "FINAL BOSS" if is_final_act else "ACT %d BOSS" % act_num
				desc = ("FINAL BOSS: %s — %s" % [demon, boss_gimmick] if is_final_act else "ACT BOSS: %s — %s" % [demon, boss_gimmick])
			else:
				var roll := randf()
				if col >= 2 and roll < 0.22:
					is_elite = true
					title = "ELITE"
					desc = "Elite combat — tougher foe, extra Souls & higher draft rarity!"
				elif col >= 2 and roll < 0.36:
					node_type = "shop"
					title = "SHOP"
					desc = "Spend Souls on cards, healing, or removing a basic card."
				elif col <= 4 and roll < 0.56:
					node_type = "event"
					title = "EVENT"
					desc = "%s offers a tempting bargain." % demon

			var node := {
				"id": node_id,
				"type": node_type,
				"is_elite": is_elite,
				"is_finale": is_finale,
				"title": title,
				"pos": pos,
				"next": [],
				"desc": desc,
			}
			col_nodes.append(node)
			all_nodes.append(node)
		columns.append(col_nodes)

	# Wire each node to at most 2 forward nodes in the next column (closest vertical slots)
	for col in range(columns.size() - 1):
		var curr_col: Array = columns[col]
		var next_col: Array = columns[col + 1]
		var incoming_count: Dictionary = {}
		for n in next_col:
			incoming_count[n["id"]] = 0

		for n in curr_col:
			var sorted_next := next_col.duplicate()
			var ny: float = n["pos"].y
			sorted_next.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return absf(a["pos"].y - ny) < absf(b["pos"].y - ny)
			)
			var out_count: int = mini(sorted_next.size(), 2 if (col == 0 or randf() < 0.65) else 1)
			var next_arr: Array = n["next"]
			for k in range(out_count):
				var tgt: Dictionary = sorted_next[k]
				next_arr.append(tgt["id"])
				incoming_count[tgt["id"]] = int(incoming_count[tgt["id"]]) + 1

		# Ensure every node in next_col has at least 1 incoming edge while keeping out-degree <= 2
		for tgt in next_col:
			if int(incoming_count[tgt["id"]]) > 0:
				continue
			var best_src: Dictionary = {}
			var best_dist := 99999.0
			for src in curr_col:
				var src_next: Array = src["next"]
				if src_next.size() < 2:
					var d := absf(src["pos"].y - tgt["pos"].y)
					if d < best_dist:
						best_dist = d
						best_src = src
			if not best_src.is_empty():
				(best_src["next"] as Array).append(tgt["id"])
				incoming_count[tgt["id"]] = 1
			else:
				# All sources already have 2 edges; swap a redundant edge on the closest source
				var closest_src: Dictionary = curr_col[0]
				var min_d := absf(closest_src["pos"].y - tgt["pos"].y)
				for src in curr_col:
					var d := absf(src["pos"].y - tgt["pos"].y)
					if d < min_d:
						min_d = d
						closest_src = src
				var sn: Array = closest_src["next"]
				for idx in range(sn.size()):
					var existing_id: String = sn[idx]
					if int(incoming_count[existing_id]) > 1:
						incoming_count[existing_id] = int(incoming_count[existing_id]) - 1
						sn[idx] = tgt["id"]
						incoming_count[tgt["id"]] = 1
						break

	return all_nodes

func _refresh_status() -> void:
	var party_txt := ""
	if NetworkManager.is_multiplayer and NetworkManager.roster.size() > 0:
		party_txt = "  •  Party Ready %d/%d" % [NetworkManager.get_ready_count(), NetworkManager.roster.size()]
	status_label.text = "%s  •  HP %d/%d  •  Souls %d  •  Deck %d%s" % [
		GameStateNode.selected_character_name,
		GameStateNode.current_hp,
		GameStateNode.max_hp,
		GameStateNode.souls,
		GameStateNode.deck.size(),
		party_txt,
	]
	if moral_meter != null and moral_meter.has_method("refresh"):
		moral_meter.call("refresh")

func _find_node(node_id: String) -> Dictionary:
	for n in act_nodes:
		if n["id"] == node_id:
			return n
	return {}

func _get_unlocked_ids() -> Array[String]:
	var result: Array[String] = []
	if GameStateNode.map_current_id == "":
		result.append("c0_fight")
		return result
	var curr := _find_node(GameStateNode.map_current_id)
	if not curr.is_empty():
		for nxt in curr["next"]:
			result.append(nxt)
	return result

func _get_node_color(node: Dictionary) -> Color:
	if node["is_finale"]:
		return Color(0.95, 0.30, 0.28)
	if node["is_elite"]:
		return Color(0.96, 0.56, 0.16)
	match node["type"]:
		"event":
			return Color(0.76, 0.42, 0.92)
		"shop":
			return Color(0.94, 0.78, 0.22)
		_:
			var lvl := _current_act_level()
			return Card.SIN_COLORS.get(lvl.sin_type if lvl != null else Card.Sin.LUST, Color(0.85, 0.3, 0.3))

func _build_map_nodes() -> void:
	for c in map_canvas.get_children():
		c.queue_free()

	var unlocked := _get_unlocked_ids()

	# Curved cartography backdrop & Bezier branch paths
	var bg_layer := _MapCartographyLayer.new()
	bg_layer.act_nodes = act_nodes
	bg_layer.unlocked_ids = unlocked
	bg_layer.current_id = GameStateNode.map_current_id
	bg_layer.cleared_ids = GameStateNode.map_cleared_ids
	bg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_layer.z_index = 0
	map_canvas.add_child(bg_layer)

	# Node buttons with procedural skull / elite-skull / event / shop icons
	var unlocked_ring_data: Array[Dictionary] = []
	var current_pin_pos := Vector2(-9999, -9999)
	for node in act_nodes:
		var nid: String = node["id"]
		var cleared := GameStateNode.map_cleared_ids.has(nid)
		var is_unlocked := nid in unlocked
		var accent := _get_node_color(node)
		var is_elite: bool = node["is_elite"]
		var is_finale: bool = node["is_finale"]
		if nid == GameStateNode.map_current_id:
			current_pin_pos = node["pos"]

		var sz := Vector2(150, 146) if is_finale else (Vector2(118, 118) if is_elite else Vector2(96, 96))
		if is_unlocked:
			unlocked_ring_data.append({"pos": node["pos"], "r": sz.x * 0.5 + 8.0, "color": accent})

		var btn := Button.new()
		btn.custom_minimum_size = sz
		btn.size = sz
		btn.pivot_offset = sz * 0.5
		btn.position = node["pos"] - sz * 0.5
		btn.z_index = 1

		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.18, 0.12, 0.18, 0.96) if is_unlocked else (Color(0.11, 0.19, 0.13, 0.90) if cleared else Color(0.08, 0.06, 0.10, 0.72))
		st.border_color = Color(1.0, 0.90, 0.45) if is_unlocked else (Color(0.38, 0.85, 0.48) if cleared else accent.darkened(0.45))
		st.border_width_left = 4 if (is_unlocked or is_finale) else 2
		st.border_width_right = 4 if (is_unlocked or is_finale) else 2
		st.border_width_top = 4 if (is_unlocked or is_finale) else 2
		st.border_width_bottom = 4 if (is_unlocked or is_finale) else 2
		var rad := 22 if is_elite else int(sz.x * 0.5)
		st.corner_radius_top_left = rad
		st.corner_radius_top_right = rad
		st.corner_radius_bottom_left = rad
		st.corner_radius_bottom_right = rad
		btn.add_theme_stylebox_override("normal", st)

		var hover_st := st.duplicate()
		hover_st.bg_color = accent.darkened(0.42)
		hover_st.border_color = Color(1.0, 0.96, 0.65)
		btn.add_theme_stylebox_override("hover", hover_st)

		var dis_st := st.duplicate()
		btn.add_theme_stylebox_override("disabled", dis_st)
		if not is_unlocked and not cleared:
			btn.modulate = Color(0.75, 0.72, 0.78, 0.82)

		# Inner icon
		var icon := _NodeIcon.new()
		icon.node_type = node["type"]
		icon.is_elite = is_elite
		icon.is_finale = is_finale
		icon.icon_color = accent.lightened(0.35) if (is_unlocked or not cleared) else Color(0.55, 0.88, 0.60)
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(icon)

		# Optional small label under the node
		var lbl_txt: String = node["title"]
		if cleared:
			lbl_txt = "✓ DONE"
		elif is_finale and lbl_txt != "":
			lbl_txt = "BOSS: " + lbl_txt
		if lbl_txt != "":
			var lbl := Label.new()
			lbl.text = lbl_txt
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", 14 if is_finale else 13)
			lbl.modulate = Color(0.55, 0.90, 0.62) if cleared else (Color(1.0, 0.86, 0.42) if is_finale else accent.lightened(0.35))
			lbl.position = Vector2(node["pos"].x - 95, node["pos"].y + sz.y * 0.5 + 4)
			lbl.size = Vector2(190, 22)
			lbl.z_index = 1
			map_canvas.add_child(lbl)

		btn.disabled = not is_unlocked
		btn.mouse_entered.connect(func():
			detail_label.text = node["desc"]
			if is_unlocked and DisplayServer.get_name() != "headless":
				var tw := btn.create_tween()
				tw.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		btn.mouse_exited.connect(func():
			if is_unlocked and DisplayServer.get_name() != "headless":
				var tw := btn.create_tween()
				tw.tween_property(btn, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		)
		btn.pressed.connect(_on_node_clicked.bind(node))
		map_canvas.add_child(btn)

		# Show co-op votes on this node
		if NetworkManager.is_multiplayer:
			var voters: Array[String] = []
			for vpid in NetworkManager.map_votes.keys():
				if str(NetworkManager.map_votes[vpid]) == nid:
					voters.append(NetworkManager.get_peer_display_name(int(vpid)).split(" ")[0])
			if voters.size() > 0:
				var v_lbl := Label.new()
				v_lbl.text = "▲ " + ", ".join(voters)
				v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v_lbl.add_theme_font_size_override("font_size", 13)
				v_lbl.modulate = Color(0.55, 0.92, 1.0)
				v_lbl.position = Vector2(node["pos"].x - 90, node["pos"].y - sz.y * 0.5 - 24)
				v_lbl.size = Vector2(180, 22)
				v_lbl.z_index = 2
				map_canvas.add_child(v_lbl)

	# Pulsing unlocked halos + current position marker overlay
	var pulse_layer := _MapPulseOverlay.new()
	pulse_layer.unlocked_rings = unlocked_ring_data
	pulse_layer.current_pin_pos = current_pin_pos
	pulse_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	pulse_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pulse_layer.z_index = 2
	map_canvas.add_child(pulse_layer)

	# Compact Map Legend (bottom-left of MapCanvas)
	_add_map_legend()

func _add_map_legend() -> void:
	var leg := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.04, 0.09, 0.84)
	st.border_color = Color(0.52, 0.44, 0.32, 0.65)
	st.set_border_width_all(1)
	st.set_corner_radius_all(8)
	st.content_margin_left = 12
	st.content_margin_right = 12
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	leg.add_theme_stylebox_override("panel", st)
	leg.position = Vector2(24, 710)
	leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg.z_index = 3
	map_canvas.add_child(leg)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg.add_child(hb)

	var entries := [
		["Available", Color(1.0, 0.90, 0.45)],
		["Cleared", Color(0.38, 0.85, 0.48)],
		["Combat", Color(0.90, 0.30, 0.28)],
		["Elite", Color(0.96, 0.58, 0.22)],
		["Event", Color(0.72, 0.46, 0.96)],
		["Shop", Color(0.96, 0.80, 0.26)],
		["Boss", Color(1.0, 0.24, 0.32)],
	]
	for item in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.color = item[1] as Color
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
		var lbl := Label.new()
		lbl.text = str(item[0])
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.modulate = Color(0.88, 0.84, 0.78)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		hb.add_child(row)

func _on_node_clicked(node: Dictionary) -> void:
	if peek_only:
		detail_label.text = "Read-only map preview during combat — click 'Return to Combat' to resume."
		return
	GameStateNode.active_node_name = node["id"]
	var n_type: String = str(node["type"])
	if NetworkManager.is_multiplayer:
		if NetworkManager.is_host:
			var waiting := NetworkManager.get_unready_other_player_names()
			if NetworkManager.active_node_id != "" and waiting.size() > 0:
				_show_unready_party_confirm(node, waiting)
				return
			NetworkManager.request_enter_map_node(node["id"], n_type, bool(node["is_elite"]), bool(node["is_finale"]))
		else:
			NetworkManager.request_map_vote(node["id"])
			detail_label.text = "Voted for this path! Waiting for host to advance."
		return
	match n_type:
		"combat":
			_start_combat_node(node["is_elite"], node["is_finale"])
		"event":
			_open_event_overlay(node["id"])
		"shop":
			_open_shop_overlay(node["id"])

func _show_unready_party_confirm(node: Dictionary, waiting_names: Array[String]) -> void:
	var dlg := ConfirmationDialog.new()
	dlg.title = "Party Still Busy"
	dlg.dialog_text = "These players haven't finished their rewards, shop, or event yet:\n\n• %s\n\nCancel to wait for them, or Proceed to pull everyone in." % "\n• ".join(waiting_names)
	dlg.ok_button_text = "Proceed Anyway"
	dlg.cancel_button_text = "Cancel"
	dlg.confirmed.connect(func():
		dlg.queue_free()
		NetworkManager.request_enter_map_node(node["id"], str(node["type"]), bool(node["is_elite"]), bool(node["is_finale"]))
	)
	dlg.canceled.connect(func():
		dlg.queue_free()
	)
	add_child(dlg)
	dlg.popup_centered()

func _start_combat_node(is_elite: bool, is_finale: bool) -> void:
	var base_lvl := _current_act_level()
	if base_lvl == null:
		return
	var lvl_to_run: Level = base_lvl
	if not is_finale:
		var act_num := base_lvl.act_number
		var scale := 0.80 + float(act_num - 1) * 0.08
		var skirmish := Level.new()
		skirmish.act_number = act_num
		skirmish.level_name = ("%s (Elite)" % base_lvl.level_name) if is_elite else base_lvl.level_name
		skirmish.sin_type = base_lvl.sin_type
		skirmish.demon_name = base_lvl.demon_name
		skirmish.demon_offer = ""
		skirmish.description = base_lvl.description
		skirmish.is_boss = false
		skirmish.board_radius = base_lvl.board_radius
		skirmish.reward_souls = (34 if is_elite else 16) + act_num * 4
		if is_elite:
			var elite_pick := EnemyEncounters.create_elite_golem(Vector2i(2, 0), scale) if (randi() % 2 == 0) else EnemyEncounters.create_elite_duelist(Vector2i(2, -1), scale)
			skirmish.enemy_configs = [elite_pick, EnemyEncounters.create_chaff_imp(Vector2i(2, 1), scale)]
		else:
			var pick := EnemyEncounters.pick_encounter_for_act(act_num, GameStateNode.used_encounter_ids)
			var enc_id: String = str(pick.get("id", ""))
			if enc_id != "" and not (enc_id in GameStateNode.used_encounter_ids):
				GameStateNode.used_encounter_ids.append(enc_id)
			skirmish.enemy_configs = pick["enemies"]
			skirmish.map_layout = pick.get("map_layout", {})
		lvl_to_run = skirmish
	GameStateNode.load_level(lvl_to_run, null)
	EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": lvl_to_run})

func select_level(index: int) -> void:
	if index < 0 or index >= levels.size():
		return
	GameStateNode.active_node_name = "act_finale"
	GameStateNode.load_level(levels[index], null)
	EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": levels[index]})

func _mark_non_combat_cleared(node_id: String) -> void:
	_close_overlay()
	if NetworkManager.is_multiplayer:
		NetworkManager.mark_local_node_done()
		if not NetworkManager.is_host:
			detail_label.text = "Done! Waiting for host to advance the party."
			_refresh_status()
			return
		if not GameStateNode.map_cleared_ids.has(node_id):
			GameStateNode.map_cleared_ids.append(node_id)
		GameStateNode.map_current_id = node_id
		NetworkManager.sync_map(GameStateNode.act_map_act, act_nodes, GameStateNode.map_current_id, GameStateNode.map_cleared_ids)
	else:
		if not GameStateNode.map_cleared_ids.has(node_id):
			GameStateNode.map_cleared_ids.append(node_id)
		GameStateNode.map_current_id = node_id
	_refresh_status()
	_build_map_nodes()

var _last_event_granted_card: Card = null

func _create_overlay(border_col: Color) -> VBoxContainer:
	_close_overlay()
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 20
	add_child(overlay_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.0)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(center)

	overlay_panel = PanelContainer.new()
	overlay_panel.theme_type_variation = &"OverlayPanel"
	overlay_panel.custom_minimum_size = Vector2(1180, 580)
	var st := overlay_panel.get_theme_stylebox("panel", "OverlayPanel").duplicate() as StyleBoxFlat
	if st != null:
		st.border_color = border_col
		overlay_panel.add_theme_stylebox_override("panel", st)
	overlay_panel.modulate.a = 0.0
	overlay_panel.scale = Vector2(0.95, 0.95)
	overlay_panel.pivot_offset = Vector2(590, 290)
	center.add_child(overlay_panel)

	if DisplayServer.get_name() != "headless":
		var tw := create_tween()
		tw.tween_property(dimmer, "color:a", 0.78, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(overlay_panel, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(overlay_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		dimmer.color.a = 0.78
		overlay_panel.modulate.a = 1.0
		overlay_panel.scale = Vector2.ONE

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_panel.add_child(vb)
	return vb

func _close_overlay() -> void:
	if overlay_layer != null and is_instance_valid(overlay_layer):
		overlay_layer.queue_free()
		overlay_layer = null
	overlay_panel = null

func _open_apostate_forge_event(node_id: String) -> void:
	var vb := _create_overlay(Color(0.74, 0.44, 0.96))

	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "THE FORBIDDEN FORGE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(0.86, 0.62, 1.0)
	vb.add_child(title)

	var offer: Array[Dictionary] = ApostateForge.roll_random_offer(6)
	var chosen_flags: Array[bool] = [false, false, false, false, false, false]
	var budget_lbl := Label.new()
	budget_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	budget_lbl.add_theme_font_size_override("font_size", 20)
	budget_lbl.modulate = Color(1.0, 0.88, 0.42)
	vb.add_child(budget_lbl)

	var name_row := HBoxContainer.new()
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 10)
	vb.add_child(name_row)

	var name_hdr := Label.new()
	name_hdr.text = "Card Name:"
	name_row.add_child(name_hdr)

	var name_edit := LineEdit.new()
	name_edit.custom_minimum_size = Vector2(260, 34)
	name_edit.text = GameStateNode.apostate_card_name
	name_row.add_child(name_edit)

	var body_row := HBoxContainer.new()
	body_row.alignment = BoxContainer.ALIGNMENT_CENTER
	body_row.add_theme_constant_override("separation", 28)
	vb.add_child(body_row)

	var left_list := VBoxContainer.new()
	left_list.add_theme_constant_override("separation", 8)
	left_list.custom_minimum_size = Vector2(460, 290)
	body_row.add_child(left_list)

	var preview_host := Control.new()
	preview_host.custom_minimum_size = Vector2(204, 260)
	body_row.add_child(preview_host)

	var bind_btn := Button.new()
	bind_btn.theme_type_variation = &"AccentButton"
	bind_btn.custom_minimum_size = Vector2(300, 50)
	bind_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(bind_btn)

	var btn_refs: Array[Button] = []
	var get_selected_specs := func() -> Array[Dictionary]:
		var arr: Array[Dictionary] = []
		for i in range(offer.size()):
			if chosen_flags[i]:
				arr.append(offer[i])
		return arr

	var get_spent := func() -> int:
		var s := 0
		for i in range(offer.size()):
			if chosen_flags[i]:
				s += int(offer[i]["pts"])
		return s

	var refresh_forge := func() -> void:
		var spent: int = get_spent.call()
		var rem: int = ApostateForge.CRAFT_BUDGET - spent
		budget_lbl.text = "Apostate Forge Budget: %d / %d pts remaining  (independent of Souls)" % [rem, ApostateForge.CRAFT_BUDGET]
		var sel: Array[Dictionary] = get_selected_specs.call()
		bind_btn.disabled = sel.is_empty()
		bind_btn.text = "Bind '%s' to Deck (%d effect%s)" % [
			name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "Apocrypha",
			sel.size(),
			"" if sel.size() == 1 else "s",
		]
		for i in range(offer.size()):
			var b := btn_refs[i]
			var pts := int(offer[i]["pts"])
			var desc := ApostateForge.format_spec(offer[i])
			if chosen_flags[i]:
				b.text = "✓ [SELL +%d pt]  %s" % [pts, desc]
				b.modulate = Color(0.68, 1.0, 0.72)
				b.disabled = false
			else:
				b.text = "[BUY %d pt]  %s" % [pts, desc]
				b.modulate = Color(1.0, 1.0, 1.0)
				b.disabled = (pts > rem)
		for ch in preview_host.get_children():
			ch.queue_free()
		var preview_card := ApostateForge.build_card(sel, name_edit.text)
		var cui := CardUI.new()
		cui.setup(preview_card, true)
		cui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_host.add_child(cui)

	for i in range(offer.size()):
		var b := Button.new()
		b.custom_minimum_size = Vector2(440, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			if chosen_flags[i]:
				chosen_flags[i] = false
				Sfx.play("click")
			else:
				var rem: int = ApostateForge.CRAFT_BUDGET - int(get_spent.call())
				if int(offer[i]["pts"]) <= rem:
					chosen_flags[i] = true
					Sfx.play("power")
			refresh_forge.call()
		)
		left_list.add_child(b)
		btn_refs.append(b)

	name_edit.text_changed.connect(func(_t): refresh_forge.call())
	bind_btn.pressed.connect(func():
		var sel: Array[Dictionary] = get_selected_specs.call()
		if sel.is_empty():
			return
		var final_name := name_edit.text.strip_edges()
		if final_name == "":
			final_name = "Apocrypha"
		GameStateNode.apostate_crafted = true
		GameStateNode.apostate_card_name = final_name
		GameStateNode.apostate_card_specs = sel.duplicate(true)
		ApostateForge.sync_card_to_deck(GameStateNode.deck, GameStateNode.apostate_card_specs, final_name)
		Sfx.play("power")
		_mark_non_combat_cleared(node_id)
	)
	refresh_forge.call()

func _open_event_overlay(node_id: String) -> void:
	Sfx.play("event_open")
	if GameStateNode.selected_character_name == "Apostate" and not GameStateNode.apostate_crafted:
		_open_apostate_forge_event(node_id)
		return
	var lvl := _current_act_level()
	var sin_t := lvl.sin_type if lvl != null else Card.Sin.LUST
	var act_num := lvl.act_number if lvl != null else 1
	var ev: Dictionary = _EventLib.pick_event_for_act(act_num, GameStateNode.used_event_ids)
	var ev_id: StringName = ev.get("id", &"")
	if ev_id != &"" and not (ev_id in GameStateNode.used_event_ids):
		GameStateNode.used_event_ids.append(ev_id)

	var accent_col: Color = Card.SIN_COLORS.get(sin_t, Color(0.76, 0.42, 0.92))
	var sin_label: String = str(Card.SIN_NAMES.get(sin_t, "INFERNAL")).to_upper()
	var vb := _create_overlay(accent_col)

	var ev_id_str := String(ev_id)
	var act_tag := ("ACT %d  •  %s" % [act_num, sin_label]) if int(ev.get("act", 0)) > 0 else ("SIN PACT" if ev_id_str.begins_with("pact_") else "DARK ENCOUNTER")
	if ev.has("requires_flag") or ev.has("requires_card"):
		act_tag = "CHRONICLE  •  ACT %d" % act_num

	# Two-column gothic tome layout: Illuminated Sin Vignette (left) + Narrative & Choices (right)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 26)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(cols)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 12)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_child(left_col)

	var vignette := _EventVignette.new()
	vignette.custom_minimum_size = Vector2(268, 392)
	vignette.accent_color = accent_col
	vignette.sin_type = sin_t
	vignette.banner_tag = act_tag
	left_col.add_child(vignette)

	# Compact stat strip under the vignette
	var stat_box := PanelContainer.new()
	var sst := StyleBoxFlat.new()
	sst.bg_color = Color(0.07, 0.04, 0.09, 0.90)
	sst.border_color = accent_col.darkened(0.35)
	sst.set_border_width_all(1)
	sst.set_corner_radius_all(6)
	sst.content_margin_left = 10
	sst.content_margin_right = 10
	sst.content_margin_top = 6
	sst.content_margin_bottom = 6
	stat_box.add_theme_stylebox_override("panel", sst)
	left_col.add_child(stat_box)

	var stat_lbl := Label.new()
	stat_lbl.text = "HP %d/%d  •  Souls %d\nCorruption %d" % [GameStateNode.current_hp, GameStateNode.max_hp, GameStateNode.souls, GameStateNode.corruption]
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.add_theme_font_size_override("font_size", 14)
	stat_lbl.modulate = Color(0.88, 0.84, 0.80)
	stat_box.add_child(stat_lbl)

	# Right column: Title, decorative divider, narrative parchment box, styled choice cards
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(780, 0)
	right_col.add_theme_constant_override("separation", 14)
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_child(right_col)

	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = str(ev.get("title", "Infernal Shrine"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.modulate = Color(1.0, 0.90, 0.56)
	right_col.add_child(title)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 2)
	rule.color = Color(accent_col.r, accent_col.g, accent_col.b, 0.65)
	right_col.add_child(rule)

	var story_panel := PanelContainer.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.08, 0.05, 0.10, 0.88)
	pst.border_color = accent_col
	pst.border_width_left = 4
	pst.border_width_top = 1
	pst.border_width_right = 1
	pst.border_width_bottom = 1
	pst.set_corner_radius_all(6)
	pst.content_margin_left = 20
	pst.content_margin_right = 20
	pst.content_margin_top = 16
	pst.content_margin_bottom = 16
	story_panel.add_theme_stylebox_override("panel", pst)
	right_col.add_child(story_panel)

	var body := Label.new()
	body.text = str(ev.get("text", "A strange presence lingers here."))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(730, 0)
	body.add_theme_font_size_override("font_size", 20)
	body.modulate = Color(0.95, 0.91, 0.86)
	story_panel.add_child(body)

	if DisplayServer.get_name() != "headless":
		body.visible_ratio = 0.0
		var rtw := create_tween()
		rtw.tween_property(body, "visible_ratio", 1.0, 0.52).set_trans(Tween.TRANS_LINEAR)

	var prim_sin := GameStateNode.get_primary_sin_for_character(GameStateNode.selected_character_name)
	var choices: Array = ev.get("choices", [])
	for idx in range(choices.size()):
		var ch: Dictionary = choices[idx]
		var is_check: bool = bool(ch.get("is_check", false))
		var is_secret: bool = bool(ch.get("secret", false))
		var auto_sin: int = int(ch.get("auto_sin", -1))
		var is_auto := is_check and auto_sin >= 0 and (prim_sin == auto_sin or auto_sin == GameStateNode.venial_sin)

		var b := Button.new()
		b.custom_minimum_size = Vector2(770, 56)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var rew_d: Dictionary = ch.get("success_reward", {}) if is_check else ch.get("reward", {})
		var dc_hint := int(rew_d.get("corruption", 0))
		var moral_tag := ""
		if not is_secret:
			if dc_hint > 0:
				moral_tag = "  [Corrupting]"
			elif dc_hint < 0 or rew_d.has("virtue"):
				moral_tag = "  [Virtuous]"
		if is_auto:
			b.text = "  ★  %s   [Auto-Success: %s]%s" % [str(ch.get("label", "Act")), GameStateNode.selected_character_name, moral_tag]
			b.theme_type_variation = &"AccentButton"
		elif is_check:
			var c_sin: int = int(ch.get("check_sin", Card.Sin.WRATH))
			var sin_name: String = Card.SIN_NAMES.get(c_sin, "Sin")
			var req_txt := ("Requires %s" % sin_name) if ch.get("check_type", "require") == "require" else ("Avoid %s" % sin_name)
			b.text = "  ♦  %s   [Draw Check: %s]%s" % [str(ch.get("label", "Act")), req_txt, moral_tag]
			b.theme_type_variation = &"AccentButton"
		elif is_secret:
			b.text = "  ?  %s   [Outcome Unknown]" % str(ch.get("label", "Act"))
			b.theme_type_variation = &"SecondaryButton"
			b.modulate = Color(0.95, 0.86, 1.0)
		else:
			b.text = "  ›  %s%s" % [str(ch.get("label", "Continue")), moral_tag]
			b.theme_type_variation = &"SecondaryButton"
			if dc_hint > 0:
				b.modulate = Color(1.0, 0.78, 0.76)
			elif dc_hint < 0 or rew_d.has("virtue"):
				b.modulate = Color(0.76, 0.96, 1.0)

		b.pressed.connect(func():
			if is_check:
				_resolve_event_check(ev, ch, node_id, accent_col)
			else:
				var notes := _apply_event_outcome(ch.get("reward", {}))
				var out_txt := str(ch.get("outcome_text", ""))
				if out_txt == "":
					out_txt = "Your decision echoes through the chamber as fate settles."
				var card_cap := "ACQUIRED CARD" if _last_event_granted_card != null else ""
				Sfx.play("power" if _last_event_granted_card != null else "click")
				_show_event_result(str(ev.get("title", "Outcome")), out_txt, notes, true, node_id, accent_col, _last_event_granted_card, card_cap, "FATE SEALED" if is_secret else "OUTCOME")
		)
		right_col.add_child(b)
		if DisplayServer.get_name() != "headless":
			b.modulate.a = 0.0
			var btw := create_tween()
			btw.tween_interval(0.14 + float(idx) * 0.07)
			btw.tween_property(b, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _resolve_event_check(ev: Dictionary, choice: Dictionary, node_id: String, accent_col: Color) -> void:
	var deck_pool := GameStateNode.deck
	var drawn: Card = deck_pool[randi() % deck_pool.size()] if deck_pool.size() > 0 else CardLibrary.create_strike()
	var sin_names: Array[String] = []
	for s in drawn.sins:
		sin_names.append(Card.SIN_NAMES.get(s, "Neutral"))
	var sin_tag := ", ".join(sin_names) if sin_names.size() > 0 else "Neutral"

	var check_sin: int = int(choice.get("check_sin", Card.Sin.WRATH))
	var auto_sin: int = int(choice.get("auto_sin", -1))
	var prim_sin := GameStateNode.get_primary_sin_for_character(GameStateNode.selected_character_name)
	if auto_sin >= 0 and (prim_sin == auto_sin or auto_sin == GameStateNode.venial_sin):
		var auto_txt := str(choice.get("auto_text", choice.get("success_text", "Your nature answers effortlessly.")))
		var auto_notes := _apply_event_outcome(choice.get("success_reward", {}))
		Sfx.play("check_pass")
		var feat_c := _last_event_granted_card
		_show_event_result(str(ev.get("title", "Event")), auto_txt, auto_notes, true, node_id, accent_col, feat_c, "ACQUIRED CARD" if feat_c != null else "", "AUTO-SUCCESS  •  %s" % GameStateNode.selected_character_name.to_upper())
		return
	var has_sin := check_sin in drawn.sins
	var success: bool = has_sin if choice.get("check_type", "require") == "require" else (not has_sin)
	var outcome_text: String = str(choice.get("success_text", "Success!")) if success else str(choice.get("fail_text", "Failed!"))
	var reward: Dictionary = choice.get("success_reward", {}) if success else choice.get("fail_reward", {})
	var notes := _apply_event_outcome(reward)
	var drawn_line := "You drew %s (%s).\n\n%s" % [drawn.name, sin_tag, outcome_text]
	Sfx.play("check_pass" if success else "check_fail")
	_show_event_result(str(ev.get("title", "Event")), drawn_line, notes, success, node_id, accent_col, drawn, "DRAWN FROM DECK", "CHECK PASSED" if success else "CHECK FAILED")

func _show_event_result(ev_title: String, body_text: String, notes: Array[String], success: bool, node_id: String, accent_col: Color, featured_card: Card = null, card_caption: String = "", badge_text: String = "OUTCOME") -> void:
	var res_col := Color(0.42, 0.90, 0.56) if success else Color(0.95, 0.34, 0.30)
	var vb := _create_overlay(res_col)

	var badge := Label.new()
	badge.theme_type_variation = &"SubtitleLabel"
	badge.text = badge_text
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.modulate = res_col.lightened(0.2)
	vb.add_child(badge)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = ev_title
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(1.0, 0.90, 0.56)
	vb.add_child(hdr)

	var content_row := HBoxContainer.new()
	content_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content_row.add_theme_constant_override("separation", 30)
	vb.add_child(content_row)

	if featured_card != null:
		var card_col := VBoxContainer.new()
		card_col.alignment = BoxContainer.ALIGNMENT_CENTER
		card_col.add_theme_constant_override("separation", 8)
		content_row.add_child(card_col)

		if card_caption != "":
			var cap := Label.new()
			cap.text = card_caption
			cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cap.add_theme_font_size_override("font_size", 13)
			cap.modulate = Color(0.86, 0.80, 0.92)
			card_col.add_child(cap)

		var cui := CardUI.new()
		cui.setup(featured_card, true)
		cui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_col.add_child(cui)
		if DisplayServer.get_name() != "headless":
			cui.scale = Vector2(0.75, 0.75)
			cui.modulate.a = 0.0
			var ctw := create_tween()
			ctw.tween_property(cui, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ctw.parallel().tween_property(cui, "modulate:a", 1.0, 0.24)

	var text_col := VBoxContainer.new()
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 16)
	content_row.add_child(text_col)

	var story_panel := PanelContainer.new()
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.08, 0.05, 0.10, 0.88)
	pst.border_color = res_col
	pst.border_width_left = 4
	pst.border_width_top = 1
	pst.border_width_right = 1
	pst.border_width_bottom = 1
	pst.set_corner_radius_all(6)
	pst.content_margin_left = 20
	pst.content_margin_right = 20
	pst.content_margin_top = 16
	pst.content_margin_bottom = 16
	story_panel.add_theme_stylebox_override("panel", pst)
	text_col.add_child(story_panel)

	var body := Label.new()
	body.text = body_text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if featured_card != null else HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(620 if featured_card != null else 860, 0)
	body.add_theme_font_size_override("font_size", 21)
	story_panel.add_child(body)

	if notes.size() > 0:
		var pills_box := VBoxContainer.new()
		pills_box.add_theme_constant_override("separation", 6)
		text_col.add_child(pills_box)
		for n_txt in notes:
			var n_lbl := Label.new()
			n_lbl.text = "•  " + n_txt
			n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if featured_card != null else HORIZONTAL_ALIGNMENT_CENTER
			n_lbl.add_theme_font_size_override("font_size", 18)
			var lower_n := n_txt.to_lower()
			if "-" in n_txt or "corruption +" in lower_n or "burden" in lower_n:
				n_lbl.modulate = Color(1.0, 0.56, 0.52)
			elif "relic" in lower_n or "card" in lower_n or "unlocked" in lower_n or "transformed" in lower_n:
				n_lbl.modulate = Color(1.0, 0.88, 0.42)
			else:
				n_lbl.modulate = Color(0.58, 0.96, 0.68)
			pills_box.add_child(n_lbl)

	var cont := Button.new()
	cont.theme_type_variation = &"AccentButton"
	cont.text = "Continue Ascent"
	cont.custom_minimum_size = Vector2(260, 52)
	cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cont.pressed.connect(func(): _mark_non_combat_cleared(node_id))
	vb.add_child(cont)

func _apply_event_outcome(r: Dictionary) -> Array[String]:
	_last_event_granted_card = null
	var notes: Array[String] = []
	if bool(r.get("heal_full", false)):
		GameStateNode.current_hp = GameStateNode.max_hp
		notes.append("Healed to full HP.")
	if r.has("max_hp"):
		var dm: int = int(r["max_hp"])
		GameStateNode.max_hp = maxi(10, GameStateNode.max_hp + dm)
		GameStateNode.current_hp = mini(GameStateNode.max_hp, GameStateNode.current_hp + maxi(0, dm))
		notes.append("Max HP %+d." % dm)
	if r.has("hp"):
		var dh: int = int(r["hp"])
		GameStateNode.current_hp = clampi(GameStateNode.current_hp + dh, 1, GameStateNode.max_hp)
		notes.append("HP %+d." % dh)
	if r.has("souls"):
		var ds: int = int(r["souls"])
		GameStateNode.souls = maxi(0, GameStateNode.souls + ds)
		notes.append("Souls %+d." % ds)
	if r.has("corruption"):
		var dc: int = int(r["corruption"])
		GameStateNode.shift_corruption(dc)
		var m_lbl := GameStateNode.get_moral_label()
		if dc > 0:
			notes.append("Moral Meter shifts toward Corruption (%+d — %s)." % [dc, m_lbl])
		elif dc < 0:
			notes.append("Moral Meter shifts toward Pure (%d — %s)." % [dc, m_lbl])
	if r.has("strength"):
		var dst: int = int(r["strength"])
		GameStateNode.bonus_strength += dst
		notes.append("Permanent Strength %+d." % dst)
	if r.has("set_flag"):
		GameStateNode.story_flags[str(r["set_flag"])] = true
	if r.has("unlock_sin"):
		var usin: int = int(r["unlock_sin"])
		var sname: String = str(Card.SIN_NAMES.get(usin, "Sin"))
		if GameStateNode.unlock_draft_sin(usin):
			notes.append("Unlocked %s cards for future combat drafts!" % sname)
		else:
			GameStateNode.souls += 15
			GameStateNode.current_hp = mini(GameStateNode.max_hp, GameStateNode.current_hp + 6)
			notes.append("Already aligned with %s — minor boon: +15 Souls, +6 HP." % sname)
	if r.has("add_sin_card"):
		var picks := CardLibrary.pick_draft_choices(1, int(r["add_sin_card"]), mini(7, GameStateNode.current_act + 1))
		if picks.size() > 0:
			GameStateNode.add_card_to_deck(picks[0])
			_last_event_granted_card = picks[0]
			notes.append("Added card '%s' to your deck." % picks[0].name)
	if r.has("add_card_id"):
		var c := CardLibrary.get_card_by_id(StringName(r["add_card_id"]))
		if c != null:
			GameStateNode.add_card_to_deck(c)
			_last_event_granted_card = c
			notes.append("Added '%s' to your deck." % c.name)
	if r.has("replace_card_id"):
		var pair: Array = r["replace_card_id"]
		if pair.size() >= 2:
			var old_id := StringName(pair[0])
			var new_c := CardLibrary.get_card_by_id(StringName(pair[1]))
			var found_old := false
			for i in range(GameStateNode.deck.size()):
				if GameStateNode.deck[i] != null and GameStateNode.deck[i].get_effective_id() == old_id:
					GameStateNode.deck.remove_at(i)
					found_old = true
					break
			if found_old and new_c != null:
				GameStateNode.add_card_to_deck(new_c)
				_last_event_granted_card = new_c
				notes.append("Transformed into '%s'!" % new_c.name)
			elif not found_old:
				GameStateNode.souls += 20
				notes.append("Keepsake was no longer in deck — received +20 Souls instead.")
	if bool(r.get("remove_basic", false)) and GameStateNode.deck.size() > 5:
		var removed_name := ""
		for i in range(GameStateNode.deck.size()):
			var dcard: Card = GameStateNode.deck[i]
			if dcard.id == &"strike" or dcard.id == &"walk":
				removed_name = dcard.name
				GameStateNode.deck.remove_at(i)
				break
		if removed_name == "":
			removed_name = GameStateNode.deck[0].name
			GameStateNode.deck.remove_at(0)
		notes.append("Removed '%s' from your deck." % removed_name)
	if r.has("relic_id"):
		var rid := StringName(r["relic_id"])
		var rel = _RelicLib.get_relic_by_id(rid)
		if rel != null:
			GameStateNode.add_relic(rid)
			notes.append("Relic: %s — %s" % [rel.name, rel.description])
	if bool(r.get("random_relic", false)):
		var rr: Array = _RelicLib.pick_random_relics(1, GameStateNode.relics)
		if rr.size() > 0:
			GameStateNode.add_relic(rr[0].id)
			notes.append("Relic: %s (%s) — %s" % [rr[0].name, rr[0].rarity, rr[0].description])
	_refresh_status()
	return notes

func _open_shop_overlay(node_id: String) -> void:
	var lvl := _current_act_level()
	var act_num := lvl.act_number if lvl != null else 1
	var vb := _create_overlay(Color(0.94, 0.74, 0.18))

	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 18)
	vb.add_child(top_bar)

	if ResourceLoader.exists("res://assets/ui/icons/soul_merchant.png"):
		var merch_frame := PanelContainer.new()
		var mf_st := StyleBoxFlat.new()
		mf_st.bg_color = Color(0.08, 0.05, 0.10, 0.94)
		mf_st.border_color = Color(0.92, 0.74, 0.28, 0.85)
		mf_st.set_border_width_all(2)
		mf_st.set_corner_radius_all(8)
		mf_st.set_content_margin_all(4)
		merch_frame.add_theme_stylebox_override("panel", mf_st)
		var merch_tex := TextureRect.new()
		merch_tex.texture = ResourceLoader.load("res://assets/ui/icons/soul_merchant.png") as Texture2D
		merch_tex.custom_minimum_size = Vector2(52, 52)
		merch_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		merch_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		merch_frame.add_child(merch_tex)
		top_bar.add_child(merch_frame)

	if ResourceLoader.exists("res://assets/ui/icons/relic_greed.png"):
		var coin_tex := TextureRect.new()
		coin_tex.texture = ResourceLoader.load("res://assets/ui/icons/relic_greed.png") as Texture2D
		coin_tex.custom_minimum_size = Vector2(28, 28)
		coin_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top_bar.add_child(coin_tex)

	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "SOUL MERCHANT  •  %d Souls  •  HP %d/%d" % [GameStateNode.souls, GameStateNode.current_hp, GameStateNode.max_hp]
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_bar.add_child(title)

	var view_deck_btn := Button.new()
	view_deck_btn.theme_type_variation = &"SecondaryButton"
	view_deck_btn.text = "View Deck (%d)" % GameStateNode.deck.size()
	view_deck_btn.custom_minimum_size = Vector2(180, 42)
	view_deck_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.DECK, {}))
	top_bar.add_child(view_deck_btn)

	var main_row := HBoxContainer.new()
	main_row.alignment = BoxContainer.ALIGNMENT_CENTER
	main_row.add_theme_constant_override("separation", 26)
	vb.add_child(main_row)

	# Left stall: 3 Cards for Sale
	var cards_panel := PanelContainer.new()
	var cp_st := StyleBoxFlat.new()
	cp_st.bg_color = Color(0.08, 0.05, 0.10, 0.86)
	cp_st.border_color = Color(0.84, 0.66, 0.28, 0.65)
	cp_st.set_border_width_all(2)
	cp_st.set_corner_radius_all(10)
	cp_st.content_margin_left = 18
	cp_st.content_margin_right = 18
	cp_st.content_margin_top = 14
	cp_st.content_margin_bottom = 16
	cards_panel.add_theme_stylebox_override("panel", cp_st)
	main_row.add_child(cards_panel)

	var cards_box := VBoxContainer.new()
	cards_box.add_theme_constant_override("separation", 12)
	cards_panel.add_child(cards_box)

	var cards_hdr := Label.new()
	cards_hdr.theme_type_variation = &"SubtitleLabel"
	cards_hdr.text = "WARES — CARDS"
	cards_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cards_hdr.modulate = Color(1.0, 0.88, 0.45)
	cards_box.add_child(cards_hdr)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 18)
	cards_box.add_child(cards_row)

	var refresh_all_affordability := [] # populated with callables once buttons exist
	var sync_shop_ui := func():
		title.text = "SOUL MERCHANT  •  %d Souls  •  HP %d/%d" % [GameStateNode.souls, GameStateNode.current_hp, GameStateNode.max_hp]
		view_deck_btn.text = "View Deck (%d)" % GameStateNode.deck.size()
		_refresh_status()
		for cb in refresh_all_affordability:
			(cb as Callable).call()

	var has_scales := GameStateNode.has_relic(&"gilded_scales")
	var stock := CardLibrary.pick_draft_choices(3, lvl.sin_type if lvl != null else -1, act_num)
	var sale_idx := randi() % maxi(1, stock.size())
	for ci in range(stock.size()):
		var c: Card = stock[ci]
		var is_sale := (ci == sale_idx)
		var price := 85 if c.rarity == "Forbidden" else (60 if c.rarity == "Rare" else 40)
		if is_sale:
			price = int(round(float(price) * 0.5))
		if has_scales:
			price = int(round(float(price) * 0.75))
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 8)
		var sale_lbl := Label.new()
		sale_lbl.text = "★ 50% OFF ★" if is_sale else " "
		sale_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sale_lbl.add_theme_font_size_override("font_size", 14)
		sale_lbl.modulate = Color(1.0, 0.88, 0.30)
		col.add_child(sale_lbl)
		var ui := CardUI.new()
		ui.setup(c, true)
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(ui)

		var bought := [false]
		var buy_btn := Button.new()
		buy_btn.custom_minimum_size = Vector2(180, 40)
		buy_btn.text = "Buy (%d Souls)" % price
		buy_btn.disabled = GameStateNode.souls < price
		refresh_all_affordability.append(func():
			if not bought[0]:
				buy_btn.disabled = GameStateNode.souls < price
		)
		buy_btn.pressed.connect(func():
			if GameStateNode.souls >= price and not bought[0]:
				bought[0] = true
				Sfx.play("buy")
				GameStateNode.souls -= price
				GameStateNode.add_card_to_deck(c)
				buy_btn.disabled = true
				buy_btn.text = "Purchased"
				sync_shop_ui.call()
		)
		col.add_child(buy_btn)
		cards_row.add_child(col)

	# Right stall: Merchant Services
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(300, 0)
	right_panel.add_theme_stylebox_override("panel", cp_st.duplicate())
	main_row.add_child(right_panel)

	var services := VBoxContainer.new()
	services.add_theme_constant_override("separation", 14)
	services.alignment = BoxContainer.ALIGNMENT_CENTER
	right_panel.add_child(services)

	var srv_hdr := Label.new()
	srv_hdr.theme_type_variation = &"SubtitleLabel"
	srv_hdr.text = "SERVICES"
	srv_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	srv_hdr.modulate = Color(1.0, 0.88, 0.45)
	services.add_child(srv_hdr)

	var heal_price := 34 if has_scales else 45
	var heal_used := [false]
	var heal_btn := Button.new()
	heal_btn.custom_minimum_size = Vector2(0, 48)
	heal_btn.text = "Heal +20 HP (%d Souls)" % heal_price
	heal_btn.disabled = GameStateNode.souls < heal_price or GameStateNode.current_hp >= GameStateNode.max_hp
	refresh_all_affordability.append(func():
		if not heal_used[0]:
			heal_btn.disabled = GameStateNode.souls < heal_price or GameStateNode.current_hp >= GameStateNode.max_hp
	)
	heal_btn.pressed.connect(func():
		if GameStateNode.souls >= heal_price and not heal_used[0]:
			heal_used[0] = true
			Sfx.play("heal")
			GameStateNode.souls -= heal_price
			GameStateNode.current_hp = mini(GameStateNode.max_hp, GameStateNode.current_hp + 20)
			heal_btn.disabled = true
			heal_btn.text = "Healed!"
			sync_shop_ui.call()
	)
	services.add_child(heal_btn)

	var purge_price := 49 if has_scales else 65
	var purge_btn := Button.new()
	purge_btn.custom_minimum_size = Vector2(0, 48)
	purge_btn.text = "Remove a Card (%d Souls)" % purge_price
	purge_btn.disabled = GameStateNode.souls < purge_price or GameStateNode.deck.size() <= 5
	refresh_all_affordability.append(func():
		if purge_btn.text != "Card Removed!":
			purge_btn.disabled = GameStateNode.souls < purge_price or GameStateNode.deck.size() <= 5
	)
	purge_btn.pressed.connect(func():
		if GameStateNode.souls >= purge_price and GameStateNode.deck.size() > 5:
			_open_remove_card_picker(purge_price, purge_btn, title)
	)
	services.add_child(purge_btn)

	# Bottom shelf: 3 Distinct Relics with full inline descriptions
	var shop_relics: Array = _RelicLib.pick_random_relics(3, GameStateNode.relics)
	if shop_relics.size() > 0:
		var relics_panel := PanelContainer.new()
		relics_panel.add_theme_stylebox_override("panel", cp_st.duplicate())
		vb.add_child(relics_panel)

		var rel_vbox := VBoxContainer.new()
		rel_vbox.add_theme_constant_override("separation", 10)
		relics_panel.add_child(rel_vbox)

		var rel_hdr := Label.new()
		rel_hdr.theme_type_variation = &"SubtitleLabel"
		rel_hdr.text = "RELICS"
		rel_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rel_hdr.modulate = Color(1.0, 0.88, 0.45)
		rel_vbox.add_child(rel_hdr)

		var rel_row := HBoxContainer.new()
		rel_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rel_row.add_theme_constant_override("separation", 16)
		rel_vbox.add_child(rel_row)

		for sr in shop_relics:
			var rprice: int = _RelicLib.get_shop_price(sr, has_scales)
			var rel_card := PanelContainer.new()
			rel_card.custom_minimum_size = Vector2(340, 0)
			var rc_st := StyleBoxFlat.new()
			rc_st.bg_color = Color(0.12, 0.08, 0.15, 0.94)
			rc_st.border_color = sr.color
			rc_st.set_border_width_all(2)
			rc_st.set_corner_radius_all(8)
			rc_st.content_margin_left = 14
			rc_st.content_margin_right = 14
			rc_st.content_margin_top = 10
			rc_st.content_margin_bottom = 10
			rel_card.add_theme_stylebox_override("panel", rc_st)
			rel_row.add_child(rel_card)

			var rvb := VBoxContainer.new()
			rvb.add_theme_constant_override("separation", 8)
			rel_card.add_child(rvb)

			var r_hdr_row := HBoxContainer.new()
			r_hdr_row.add_theme_constant_override("separation", 10)
			rvb.add_child(r_hdr_row)

			var r_icon_tex: Texture2D = sr.get_icon() if sr.has_method("get_icon") else null
			if r_icon_tex != null:
				var r_icon := TextureRect.new()
				r_icon.texture = r_icon_tex
				r_icon.custom_minimum_size = Vector2(36, 36)
				r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				r_hdr_row.add_child(r_icon)

			var r_top := Label.new()
			r_top.text = "%s  [%s]" % [sr.name, sr.rarity]
			r_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r_top.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r_top.add_theme_font_size_override("font_size", 17)
			r_top.modulate = sr.color.lightened(0.25)
			r_hdr_row.add_child(r_top)

			var r_desc := Label.new()
			r_desc.text = sr.description
			r_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			r_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			r_desc.add_theme_font_size_override("font_size", 14)
			r_desc.modulate = Color(0.90, 0.86, 0.80)
			rvb.add_child(r_desc)

			var r_bought := [false]
			var rel_btn := Button.new()
			rel_btn.custom_minimum_size = Vector2(0, 38)
			rel_btn.text = "Buy Relic (%d Souls)" % rprice
			rel_btn.disabled = GameStateNode.souls < rprice
			refresh_all_affordability.append(func():
				if not r_bought[0]:
					rel_btn.disabled = GameStateNode.souls < rprice
			)
			rel_btn.pressed.connect(func():
				if GameStateNode.souls >= rprice and not r_bought[0]:
					r_bought[0] = true
					Sfx.play("buy")
					GameStateNode.souls -= rprice
					GameStateNode.add_relic(sr.id)
					rel_btn.disabled = true
					rel_btn.text = "Relic Acquired!"
					sync_shop_ui.call()
			)
			rvb.add_child(rel_btn)

	var leave_btn := Button.new()
	leave_btn.theme_type_variation = &"AccentButton"
	leave_btn.text = "Leave Shop & Continue"
	leave_btn.custom_minimum_size = Vector2(280, 48)
	leave_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave_btn.pressed.connect(func(): _mark_non_combat_cleared(node_id))
	vb.add_child(leave_btn)

func _open_remove_card_picker(price: int, purge_btn: Button, shop_title: Label) -> void:
	var picker_layer := CanvasLayer.new()
	picker_layer.layer = 25
	add_child(picker_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.03, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	picker_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	picker_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(1260, 680)
	center.add_child(panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	panel.add_child(pv)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "Choose a Card to Remove (%d Souls)" % price
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pv.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pv.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(grid)

	for i in range(GameStateNode.deck.size()):
		var card: Card = GameStateNode.deck[i]
		var ui := CardUI.new()
		ui.setup(card, true)
		var idx := i
		ui.clicked.connect(func(_cu):
			if idx < GameStateNode.deck.size() and GameStateNode.souls >= price:
				GameStateNode.deck.remove_at(idx)
				GameStateNode.souls -= price
				purge_btn.disabled = true
				purge_btn.text = "Card Removed!"
				shop_title.text = "SHOP — Soul Merchant  (%d Souls  •  HP %d/%d)" % [GameStateNode.souls, GameStateNode.current_hp, GameStateNode.max_hp]
				_refresh_status()
			picker_layer.queue_free()
		)
		grid.add_child(ui)

	var cancel_btn := Button.new()
	cancel_btn.theme_type_variation = &"SecondaryButton"
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(180, 44)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_btn.pressed.connect(func(): picker_layer.queue_free())
	pv.add_child(cancel_btn)


class _NodeIcon extends Control:
	var node_type: String = "combat"
	var is_elite: bool = false
	var is_finale: bool = false
	var icon_color: Color = Color(0.92, 0.88, 0.80)

	func _draw() -> void:
		var c := size * 0.5
		if node_type == "combat":
			var r := 29.0 if is_finale else (22.0 if is_elite else 15.0)
			var eye_col := Color(1.0, 0.28, 0.20) if is_finale else (Color(1.0, 0.72, 0.20) if is_elite else Color(0.10, 0.07, 0.10))
			_draw_skull(c, r, Color(0.92, 0.88, 0.80) if not is_elite else Color(0.98, 0.86, 0.65), eye_col, is_finale, is_elite)
		elif node_type == "event":
			var pts := PackedVector2Array([
				c + Vector2(0, -22), c + Vector2(18, 0), c + Vector2(0, 22), c + Vector2(-18, 0)
			])
			draw_colored_polygon(pts, icon_color)
			draw_circle(c, 5.5, Color(0.12, 0.06, 0.16))
		elif node_type == "shop":
			draw_circle(c, 19.0, Color(0.94, 0.76, 0.20))
			draw_arc(c, 19.0, 0, TAU, 24, Color(0.55, 0.38, 0.08), 2.5, true)
			draw_circle(c, 12.0, Color(0.80, 0.60, 0.14))
			draw_arc(c, 12.0, 0, TAU, 20, Color(1.0, 0.92, 0.55), 1.5, true)

	func _draw_skull(c: Vector2, r: float, bone: Color, eye_col: Color, crowned: bool, horned: bool) -> void:
		if crowned:
			var crown := PackedVector2Array([
				c + Vector2(-r * 0.75, -r * 0.72),
				c + Vector2(-r * 0.45, -r * 1.25),
				c + Vector2(0, -r * 0.88),
				c + Vector2(r * 0.45, -r * 1.25),
				c + Vector2(r * 0.75, -r * 0.72),
			])
			draw_colored_polygon(crown, Color(0.96, 0.78, 0.24))
		elif horned:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.55, -r * 0.55), c + Vector2(-r * 1.05, -r * 1.05), c + Vector2(-r * 0.25, -r * 0.78)]), Color(0.88, 0.56, 0.22))
			draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.55, -r * 0.55), c + Vector2(r * 1.05, -r * 1.05), c + Vector2(r * 0.25, -r * 0.78)]), Color(0.88, 0.56, 0.22))
		# Cranium & jaw
		draw_circle(c + Vector2(0, -r * 0.12), r * 0.82, bone)
		draw_rect(Rect2(c + Vector2(-r * 0.48, r * 0.28), Vector2(r * 0.96, r * 0.52)), bone)
		# Eye sockets
		draw_circle(c + Vector2(-r * 0.30, -r * 0.08), r * 0.22, eye_col)
		draw_circle(c + Vector2(r * 0.30, -r * 0.08), r * 0.22, eye_col)
		# Nose cavity
		var nose := PackedVector2Array([c + Vector2(0, r * 0.08), c + Vector2(-r * 0.12, r * 0.30), c + Vector2(r * 0.12, r * 0.30)])
		draw_colored_polygon(nose, Color(0.12, 0.08, 0.10))
		# Teeth gaps
		for tx in [-0.22, 0.0, 0.22]:
			draw_line(c + Vector2(r * tx, r * 0.50), c + Vector2(r * tx, r * 0.80), Color(0.12, 0.08, 0.10), 1.6)


class _EventVignette extends Control:
	var accent_color: Color = Color(0.88, 0.35, 0.62)
	var sin_type: int = Card.Sin.LUST
	var banner_tag: String = "EVENT"
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if DisplayServer.get_name() != "headless":
			var motes := CPUParticles2D.new()
			motes.position = Vector2(134, 210)
			motes.amount = 18
			motes.lifetime = 2.6
			motes.preprocess = 1.2
			motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			motes.emission_rect_extents = Vector2(105, 145)
			motes.direction = Vector2(0, -1)
			motes.spread = 28.0
			motes.gravity = Vector2(0, -12.0)
			motes.initial_velocity_min = 8.0
			motes.initial_velocity_max = 26.0
			motes.scale_amount_min = 1.8
			motes.scale_amount_max = 4.2
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.35, 0.8, 1.0])
			g.colors = PackedColorArray([Color(accent_color.r, accent_color.g, accent_color.b, 0.0), accent_color.lightened(0.32), Color(accent_color.r, accent_color.g, accent_color.b, 0.35), Color(0, 0, 0, 0)])
			motes.color_ramp = g
			motes.emitting = true
			add_child(motes)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var c := Vector2(size.x * 0.5, size.y * 0.44)
		# Deep gothic tarot card backdrop
		draw_rect(rect, Color(0.06, 0.03, 0.08, 0.96))
		# Soft layered Sin radial glow
		for i in range(4):
			var r := 118.0 - float(i) * 24.0 + sin(_t * 1.8 + float(i)) * 4.0
			var a := 0.06 + float(i) * 0.045
			draw_circle(c, r, Color(accent_color.r, accent_color.g, accent_color.b, a))

		# Ornate double brass frame + corner diamonds
		var outer := rect.grow(-4.0)
		var inner := rect.grow(-11.0)
		draw_rect(outer, accent_color.lerp(Color(0.92, 0.78, 0.42), 0.55), false, 2.4)
		draw_rect(inner, Color(accent_color.r, accent_color.g, accent_color.b, 0.45), false, 1.2)
		for corner in [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]:
			var dm := PackedVector2Array([corner + Vector2(0, -5), corner + Vector2(5, 0), corner + Vector2(0, 5), corner + Vector2(-5, 0)])
			draw_colored_polygon(dm, Color(0.98, 0.86, 0.48, 0.9))

		# Rotating sacred/infernal geometric sigil rings
		var rot1 := _t * 0.25
		var rot2 := -_t * 0.18
		draw_arc(c, 84.0, 0, TAU, 40, Color(accent_color.r, accent_color.g, accent_color.b, 0.45), 1.6, true)
		draw_arc(c, 68.0, rot1, rot1 + TAU * 0.78, 32, Color(1.0, 0.88, 0.52, 0.65), 1.8, true)
		draw_arc(c, 52.0, rot2, rot2 + TAU * 0.68, 28, Color(accent_color.r, accent_color.g, accent_color.b, 0.60), 1.5, true)

		# Hexagram / star geometry inside the medallion
		var star1 := PackedVector2Array()
		var star2 := PackedVector2Array()
		for k in range(4):
			var a1 := rot1 + TAU * float(k % 3) / 3.0
			var a2 := rot1 + PI + TAU * float(k % 3) / 3.0
			star1.append(c + Vector2(cos(a1), sin(a1)) * 62.0)
			star2.append(c + Vector2(cos(a2), sin(a2)) * 62.0)
		draw_polyline(star1, Color(1.0, 0.90, 0.58, 0.42), 1.4, true)
		draw_polyline(star2, Color(accent_color.r, accent_color.g, accent_color.b, 0.45), 1.4, true)

		# Central Sin emblem motif
		var pulse := 0.85 + 0.15 * sin(_t * 3.0)
		var col_hi := accent_color.lightened(0.32)
		match sin_type:
			Card.Sin.WRATH:
				var fl := PackedVector2Array([c + Vector2(0, -34 * pulse), c + Vector2(20, 8), c + Vector2(0, 26), c + Vector2(-20, 8)])
				draw_colored_polygon(fl, Color(1.0, 0.46, 0.14, 0.9))
				var fl2 := PackedVector2Array([c + Vector2(0, -18 * pulse), c + Vector2(10, 8), c + Vector2(0, 18), c + Vector2(-10, 8)])
				draw_colored_polygon(fl2, Color(1.0, 0.92, 0.55, 0.95))
			Card.Sin.PRIDE:
				var cr := PackedVector2Array([c + Vector2(-26, 16), c + Vector2(-30, -12), c + Vector2(-12, 0), c + Vector2(0, -26 * pulse), c + Vector2(12, 0), c + Vector2(30, -12), c + Vector2(26, 16)])
				draw_colored_polygon(cr, Color(1.0, 0.86, 0.34, 0.95))
			Card.Sin.ENVY:
				var shard := PackedVector2Array([c + Vector2(0, -32 * pulse), c + Vector2(20, 0), c + Vector2(0, 32 * pulse), c + Vector2(-20, 0)])
				draw_colored_polygon(shard, Color(0.24, 0.86, 0.72, 0.88))
				draw_circle(c, 8.0, Color(0.05, 0.16, 0.14, 0.95))
				draw_circle(c, 3.5, Color(0.75, 1.0, 0.94, 0.95))
			Card.Sin.GREED:
				draw_circle(c, 26.0 * pulse, Color(1.0, 0.80, 0.22, 0.95))
				draw_arc(c, 20.0 * pulse, 0, TAU, 24, Color(0.45, 0.28, 0.05, 0.9), 2.2, true)
				draw_circle(c, 7.0, Color(1.0, 0.96, 0.72, 0.95))
			Card.Sin.SLOTH:
				draw_arc(c, 24.0, 0.25, PI - 0.25, 18, col_hi, 3.5, true)
				draw_arc(c, 24.0, PI + 0.25, TAU - 0.25, 18, col_hi, 3.5, true)
				draw_circle(c, 10.0 * pulse, Color(0.62, 0.54, 0.92, 0.85))
			_:
				# Lust / Gluttony glowing arcane eye/chalice diamond
				var dm2 := PackedVector2Array([c + Vector2(0, -28 * pulse), c + Vector2(22, 0), c + Vector2(0, 28 * pulse), c + Vector2(-22, 0)])
				draw_colored_polygon(dm2, Color(col_hi.r, col_hi.g, col_hi.b, 0.9))
				draw_circle(c, 9.0, Color(1.0, 0.95, 0.84, 0.92))

		# Bottom engraved plaque for Act/Event tag
		var plaque := Rect2(Vector2(18, size.y - 58), Vector2(size.x - 36, 36))
		draw_rect(plaque, Color(0.09, 0.05, 0.11, 0.95))
		draw_rect(plaque, accent_color.lerp(Color(0.95, 0.82, 0.44), 0.5), false, 1.5)
		var font := ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(plaque.position.x, plaque.position.y + 23), banner_tag, HORIZONTAL_ALIGNMENT_CENTER, plaque.size.x, 13, Color(1.0, 0.90, 0.58))

class _MapCartographyLayer extends Control:
	var act_nodes: Array[Dictionary] = []
	var unlocked_ids: Array[String] = []
	var current_id: String = ""
	var cleared_ids: Array[String] = []

	func _draw() -> void:
		# Subtle infernal cartography grid & compass rings behind nodes
		var center := size * 0.5
		for r in [180.0, 340.0, 520.0]:
			draw_arc(center, r, 0, TAU, 72, Color(0.58, 0.46, 0.34, 0.08), 1.2, true)
		draw_line(Vector2(40, center.y), Vector2(size.x - 40, center.y), Color(0.58, 0.46, 0.34, 0.06), 1.0)
		draw_line(Vector2(center.x, 30), Vector2(center.x, size.y - 30), Color(0.58, 0.46, 0.34, 0.06), 1.0)

		var pos_by_id: Dictionary = {}
		for n in act_nodes:
			pos_by_id[str(n["id"])] = n["pos"]

		for node in act_nodes:
			var nid := str(node["id"])
			var cleared_from := cleared_ids.has(nid)
			var from_pos: Vector2 = node["pos"]
			for next_id_v in node["next"]:
				var next_id := str(next_id_v)
				if not pos_by_id.has(next_id):
					continue
				var to_pos: Vector2 = pos_by_id[next_id]
				var dir := to_pos - from_pos
				var perp := Vector2(-dir.y, dir.x).normalized()
				var sign_val := 1.0 if (hash(nid + next_id) % 2 == 0) else -1.0
				var ctrl := (from_pos + to_pos) * 0.5 + perp * minf(38.0, dir.length() * 0.14) * sign_val

				var active_edge := (current_id == nid) and (next_id in unlocked_ids)
				var cleared_edge := cleared_from and cleared_ids.has(next_id)
				var pts := PackedVector2Array()
				var steps := 18
				for s in range(steps + 1):
					var t := float(s) / float(steps)
					var p := (1.0 - t) * (1.0 - t) * from_pos + 2.0 * (1.0 - t) * t * ctrl + t * t * to_pos
					pts.append(p)

				if cleared_edge:
					draw_polyline(pts, Color(0.45, 0.85, 0.52, 0.65), 4.0, true)
				elif active_edge:
					# Glowing golden dashed trail
					for s in range(0, steps, 2):
						draw_line(pts[s], pts[mini(s + 1, steps)], Color(1.0, 0.88, 0.38, 0.25), 9.0, true)
						draw_line(pts[s], pts[mini(s + 1, steps)], Color(1.0, 0.90, 0.44, 0.95), 4.0, true)
				else:
					# Subtle dashed unvisited ink path
					for s in range(0, steps, 2):
						draw_line(pts[s], pts[mini(s + 1, steps)], Color(0.55, 0.44, 0.48, 0.45), 2.4, true)

class _MapPulseOverlay extends Control:
	var unlocked_rings: Array[Dictionary] = []
	var current_pin_pos: Vector2 = Vector2(-9999, -9999)
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		if DisplayServer.get_name() != "headless":
			queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_t * 3.6)
		for ring in unlocked_rings:
			var p: Vector2 = ring["pos"]
			var r: float = float(ring["r"]) + pulse * 5.0
			draw_arc(p, r, 0, TAU, 36, Color(1.0, 0.90, 0.45, 0.32 + pulse * 0.40), 2.5, true)

		if current_pin_pos.x > -1000.0:
			var pin := current_pin_pos + Vector2(0, -68 + sin(_t * 3.0) * 3.0)
			var pts := PackedVector2Array([
				pin + Vector2(0, -14), pin + Vector2(12, 0), pin + Vector2(0, 14), pin + Vector2(-12, 0)
			])
			draw_colored_polygon(pts, Color(0.98, 0.86, 0.36, 0.95))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.12, 0.06, 0.10, 0.95), 2.2, true)
			var font := ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font
			if font != null:
				draw_string(font, pin + Vector2(-24, -18), "YOU", HORIZONTAL_ALIGNMENT_CENTER, 48, 12, Color(1.0, 0.94, 0.68))
