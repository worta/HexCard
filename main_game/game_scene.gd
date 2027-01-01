extends Node2D

const DeckPileWidget := preload("res://main_game/gui_elements/deck_pile_widget.gd")
const MoralMeter := preload("res://main_game/gui_elements/moral_meter.gd")

const _RelicLib = preload("res://main_game/data/relic_library.gd")

signal level_ended(won: bool, score: int)

@onready var hex_field: HexField = %hex_field
@onready var hand: Hand = $hand
@onready var effect_handler: CardEffectHandler = $card_effect_handler
@onready var units_container: Node2D = $units
@onready var hud_layer: CanvasLayer = $control

var level: Level
var player: Player
var coop_players: Dictionary = {} # peer_id (int) -> Player
var active_actor_peer: int = 1
var _turn_seq_counter: int = 0
var _last_card_cost: int = -1
var _last_card_sins: Array[int] = []
var _pact_next_atk_bonus: int = 0
var _dmg_preview_layer: CanvasLayer = null
var _dmg_preview_labels: Array[Label] = []
var _initial_weights_applied: Dictionary = {}
var _waiting_for_initial_weights: bool = false
var _placement_phase: bool = false
var enemies: Array[Unit] = []

const COOP_SPAWN_CELLS: Array[Vector2i] = [
	Vector2i(-2, 0),
	Vector2i(-2, 1),
	Vector2i(-3, 1),
	Vector2i(-3, 0),
]

var draw_pile: Array[Card] = []
var current_hand: Array[Card] = []
var discard_pile: Array[Card] = []

var max_energy: int = 3
var energy: int = 3
var turn_number: int = 1
var _local_first_turn_done: bool = false
var _last_crumble_turn: int = 0
var is_player_turn: bool = true
var sins_played_this_turn: int = 0
var unique_sins_this_turn: Array[int] = []
var combat_over: bool = false
var _turn_weight_reverts: Array[Dictionary] = []
var _turn_strength_reverts: Array[Dictionary] = []
var _turn_temp_cards: Array[Card] = []
var active_powers: Dictionary = {} # AddPowerEffect.PowerType -> int
var _combat_temp_hp_granted: int = 0
var _sin_variety_triggered_this_turn: bool = false
var _extra_turn_queued: bool = false
var powers_bar: HBoxContainer
var relics_bar: HBoxContainer
var player_status_bar: HBoxContainer
var _saved_energy_for_next_turn: int = 0
var double_next_card: bool = false
var next_card_discount: int = 0
var _exec_coin_triggered_this_turn: bool = false
var sfx: SfxPlayer
var vfx: CardVfx
var _base_board_pos: Vector2
var _shake_strength: float = 0.0

const PLAYER_BASE_TURN_WEIGHT: int = 4
const TARGET_HAND_SIZE: int = 5
const MAX_HAND_SIZE: int = 8

var selected_card_ui: CardUI = null
var selected_card: Card = null
var selected_use_alt: bool = false
var valid_target_cells: Dictionary = {}
var _active_turn_unit: Unit = null

# Dynamic HUD elements
var title_label: Label
var stats_label: Label
var moral_meter: Control
var energy_label: Label
var pile_label: Label
var draw_pile_widget: DeckPileWidget
var discard_pile_widget: DeckPileWidget
var hint_label: Label
var end_turn_btn: Button
var overlay_layer: CanvasLayer = null
var overlay_panel: PanelContainer
var turn_order_bar: HBoxContainer
var played_history_panel: PanelContainer
var played_history_scroll: ScrollContainer
var played_history_list: VBoxContainer
var _played_history_entries: Array[Dictionary] = []
var quick_turns: bool = false
var quick_turns_check: CheckBox
var _world_env: WorldEnvironment = null
var _ambient_particles: CPUParticles2D = null
var _arena_backdrop: TextureRect = null
var _actor_spotlight: PointLight2D = null
var _custom_tooltip_layer: CanvasLayer = null
var _hand_base_y: float = 710.0
var _hand_collapsed: bool = false
var _hand_manual_open: bool = false
var _hand_tween: Tween = null
var hand_toggle_btn: Button = null
var choice_bar: HBoxContainer
var choice_primary_btn: Button
var choice_alt_btn: Button
var intent_panel: PanelContainer
var intent_list: VBoxContainer
var intent_preview_host: PanelContainer
var inspect_overlay: Control
var inspect_card_host: VBoxContainer
var _active_intent_enemy: Unit = null
var _active_intent_card: Card = null
var _pinned_intent_card: Card = null
var _pinned_intent_owner: String = ""
var _hovered_intent_enemy: Unit = null
var _intent_row_panels: Dictionary = {} # Unit -> PanelContainer
var board_inspector_panel: PanelContainer
var board_inspector_vbox: VBoxContainer
var _pinned_inspector_unit: Unit = null
var _combat_music_variant: int = 1
var _low_hp_music_active: bool = false
var _pending_move_steps: int = 0
var _pending_move_card: Card = null
var _pending_move_use_alt: bool = false
var _move_step_in_flight: bool = false
var _pending_followup_card: Card = null
var _pending_followup_use_alt: bool = false
var _pending_followup_ctx: Dictionary = {}

func _ready():
	level = GameStateNode.current_level
	if level == null and GameStateNode.levels.size() > 0:
		level = GameStateNode.levels[0]
		GameStateNode.current_level = level

	sfx = SfxPlayer.new()
	add_child(sfx)
	_combat_music_variant = randi_range(1, 3)
	_low_hp_music_active = false
	if DisplayServer.get_name() != "headless":
		var is_boss_fight := (level != null and level.is_boss) or GameStateNode.active_node_name == "act_finale"
		if is_boss_fight:
			sfx.play_music(_get_boss_music_path())
		else:
			_low_hp_music_active = is_instance_valid(player) and (float(player.hp) / float(maxi(1, player.max_hp)) <= 0.35)
			sfx.play_music(_get_combat_music_path(_combat_music_variant, _low_hp_music_active))
	vfx = CardVfx.new()
	vfx.z_index = 40
	add_child(vfx)
	hex_field.position = Vector2(990, 408)
	_base_board_pos = hex_field.position
	if hand != null:
		_hand_base_y = hand.position.y

	_build_hud()
	_setup_combat()

	hex_field.cell_clicked.connect(_on_hex_clicked)
	hex_field.cell_hovered.connect(_on_hex_hovered)
	hand.card_clicked.connect(_on_card_clicked)
	hand.card_right_clicked.connect(_on_card_right_clicked)
	if GameStateNode.is_tutorial_mode:
		_show_tutorial_coach()
	if NetworkManager.is_multiplayer:
		NetworkManager.remote_card_play_received.connect(_on_remote_card_play)
		NetworkManager.remote_end_turn_received.connect(_on_remote_end_turn)
		NetworkManager.coop_hazards_synced.connect(_on_coop_hazards_synced)
		NetworkManager.coop_crumble_synced.connect(_on_coop_crumble_synced)
		NetworkManager.coop_enemy_turn_synced.connect(_on_coop_enemy_turn_synced)
		NetworkManager.remote_move_step_received.connect(_on_remote_move_step)
		NetworkManager.coop_active_peer_synced.connect(_on_coop_active_peer_synced)
		NetworkManager.coop_full_state_synced.connect(_on_coop_full_state_synced)
		NetworkManager.coop_initial_hand_weight_synced.connect(_on_coop_initial_hand_weight_synced)
		NetworkManager.coop_ping_received.connect(_on_coop_ping_received)
		NetworkManager.coop_revive_received.connect(_on_coop_revive_received)
		NetworkManager.coop_player_placed.connect(_on_coop_player_placed)
		NetworkManager.coop_placement_done.connect(_on_coop_placement_done)
		NetworkManager.coop_player_hp_synced.connect(_on_coop_player_hp_synced)
		NetworkManager.coop_player_combat_stats_synced.connect(_on_coop_player_combat_stats_synced)
		NetworkManager.coop_victory_synced.connect(_on_coop_victory_synced)
		if not NetworkManager.is_host and NetworkManager.pending_full_state.size() > 0:
			var snap := NetworkManager.pending_full_state
			NetworkManager.pending_full_state = {}
			call_deferred("_on_coop_full_state_synced", snap)
		else:
			call_deferred("_send_initial_hand_weight")

func _exit_tree() -> void:
	GameStateNode.is_tutorial_mode = false
	GameStateNode.tutorial_kind = "basic"
	if NetworkManager.remote_card_play_received.is_connected(_on_remote_card_play):
		NetworkManager.remote_card_play_received.disconnect(_on_remote_card_play)
	if NetworkManager.remote_end_turn_received.is_connected(_on_remote_end_turn):
		NetworkManager.remote_end_turn_received.disconnect(_on_remote_end_turn)
	if NetworkManager.coop_hazards_synced.is_connected(_on_coop_hazards_synced):
		NetworkManager.coop_hazards_synced.disconnect(_on_coop_hazards_synced)
	if NetworkManager.coop_crumble_synced.is_connected(_on_coop_crumble_synced):
		NetworkManager.coop_crumble_synced.disconnect(_on_coop_crumble_synced)
	if NetworkManager.coop_enemy_turn_synced.is_connected(_on_coop_enemy_turn_synced):
		NetworkManager.coop_enemy_turn_synced.disconnect(_on_coop_enemy_turn_synced)
	if NetworkManager.remote_move_step_received.is_connected(_on_remote_move_step):
		NetworkManager.remote_move_step_received.disconnect(_on_remote_move_step)
	if NetworkManager.coop_active_peer_synced.is_connected(_on_coop_active_peer_synced):
		NetworkManager.coop_active_peer_synced.disconnect(_on_coop_active_peer_synced)
	if NetworkManager.coop_full_state_synced.is_connected(_on_coop_full_state_synced):
		NetworkManager.coop_full_state_synced.disconnect(_on_coop_full_state_synced)
	if NetworkManager.coop_initial_hand_weight_synced.is_connected(_on_coop_initial_hand_weight_synced):
		NetworkManager.coop_initial_hand_weight_synced.disconnect(_on_coop_initial_hand_weight_synced)
	if NetworkManager.coop_ping_received.is_connected(_on_coop_ping_received):
		NetworkManager.coop_ping_received.disconnect(_on_coop_ping_received)
	if NetworkManager.coop_revive_received.is_connected(_on_coop_revive_received):
		NetworkManager.coop_revive_received.disconnect(_on_coop_revive_received)
	if NetworkManager.coop_player_placed.is_connected(_on_coop_player_placed):
		NetworkManager.coop_player_placed.disconnect(_on_coop_player_placed)
	if NetworkManager.coop_placement_done.is_connected(_on_coop_placement_done):
		NetworkManager.coop_placement_done.disconnect(_on_coop_placement_done)
	if NetworkManager.coop_player_hp_synced.is_connected(_on_coop_player_hp_synced):
		NetworkManager.coop_player_hp_synced.disconnect(_on_coop_player_hp_synced)
	if NetworkManager.coop_player_combat_stats_synced.is_connected(_on_coop_player_combat_stats_synced):
		NetworkManager.coop_player_combat_stats_synced.disconnect(_on_coop_player_combat_stats_synced)
	if NetworkManager.coop_victory_synced.is_connected(_on_coop_victory_synced):
		NetworkManager.coop_victory_synced.disconnect(_on_coop_victory_synced)

func _build_hud() -> void:
	# Top bar (sleek 58px height so top hexes stay completely unobstructed)
	var top_bar := PanelContainer.new()
	top_bar.theme_type_variation = &"TopBarPanel"
	top_bar.position = Vector2(0, 0)
	top_bar.size = Vector2(1980, 58)
	var tb_style := top_bar.get_theme_stylebox("panel", "TopBarPanel").duplicate() as StyleBoxFlat
	if tb_style != null:
		tb_style.border_color = Card.SIN_COLORS.get(level.sin_type if level else Card.Sin.LUST, Color(0.8, 0.3, 0.3))
		top_bar.add_theme_stylebox_override("panel", tb_style)
	hud_layer.add_child(top_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 24)
	top_bar.add_child(hbox)

	title_label = Label.new()
	title_label.theme_type_variation = &"HeaderLabel"
	title_label.add_theme_font_size_override("font_size", 28)
	var sin_name: String = Card.SIN_NAMES.get(level.sin_type, "Hell") if level else "Hell"
	title_label.text = "Act %d  •  %s  (%s)" % [level.act_number if level else 1, level.level_name if level else "Infernal Chamber", sin_name]
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(title_label)

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 20)
	hbox.add_child(stats_label)

	moral_meter = MoralMeter.new()
	hbox.add_child(moral_meter)

	if NetworkManager.is_multiplayer and NetworkManager.is_host:
		var sync_btn := Button.new()
		sync_btn.theme_type_variation = &"SecondaryButton"
		sync_btn.text = "Sync State"
		sync_btn.tooltip_text = "Force-push full authoritative combat state to all partners."
		sync_btn.custom_minimum_size = Vector2(126, 42)
		sync_btn.pressed.connect(func(): _broadcast_full_state(false))
		hbox.add_child(sync_btn)

	var deck_btn := Button.new()
	deck_btn.theme_type_variation = &"SecondaryButton"
	deck_btn.text = "Deck"
	deck_btn.custom_minimum_size = Vector2(96, 42)
	deck_btn.pressed.connect(_open_deck_peek_overlay)
	hbox.add_child(deck_btn)

	var map_btn := Button.new()
	map_btn.theme_type_variation = &"SecondaryButton"
	map_btn.text = "Map"
	map_btn.custom_minimum_size = Vector2(96, 42)
	map_btn.pressed.connect(_open_map_peek_overlay)
	hbox.add_child(map_btn)

	var menu_btn := Button.new()
	menu_btn.theme_type_variation = &"SecondaryButton"
	menu_btn.text = "Menu"
	menu_btn.custom_minimum_size = Vector2(96, 42)
	menu_btn.pressed.connect(func(): SaveManager.open_pause_menu(false))
	hbox.add_child(menu_btn)

	# Enemy intent side panel (left side)
	intent_panel = PanelContainer.new()
	intent_panel.position = Vector2(20, 132)
	intent_panel.size = Vector2(340, 500)
	hud_layer.add_child(intent_panel)

	var intent_vbox := VBoxContainer.new()
	intent_vbox.add_theme_constant_override("separation", 10)
	intent_panel.add_child(intent_vbox)

	var intent_hdr := Label.new()
	intent_hdr.theme_type_variation = &"SubtitleLabel"
	intent_hdr.text = "ENEMY INTENTS"
	intent_hdr.add_theme_font_size_override("font_size", 18)
	intent_vbox.add_child(intent_hdr)

	intent_list = VBoxContainer.new()
	intent_list.add_theme_constant_override("separation", 10)
	intent_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	intent_vbox.add_child(intent_list)

	var intent_tip := Label.new()
	intent_tip.theme_type_variation = &"MutedLabel"
	intent_tip.text = "Hover or click a card to inspect"
	intent_tip.add_theme_font_size_override("font_size", 12)
	intent_vbox.add_child(intent_tip)

	# Enlarged enemy card preview popup (appears right next to the intent panel)
	intent_preview_host = PanelContainer.new()
	intent_preview_host.theme_type_variation = &"OverlayPanel"
	intent_preview_host.position = Vector2(374, 150)
	intent_preview_host.z_index = 20
	intent_preview_host.visible = false
	intent_preview_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(intent_preview_host)

	# Board Inspector panel (right side — inspect Enemies & Hazards on hover/click)
	board_inspector_panel = PanelContainer.new()
	board_inspector_panel.position = Vector2(1620, 132)
	board_inspector_panel.size = Vector2(340, 360)
	board_inspector_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_inspector_panel.visible = false
	hud_layer.add_child(board_inspector_panel)

	board_inspector_vbox = VBoxContainer.new()
	board_inspector_vbox.add_theme_constant_override("separation", 8)
	board_inspector_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_inspector_panel.add_child(board_inspector_vbox)

	# Right-click large card inspect overlay (dedicated top CanvasLayer above all HUD text)
	var inspect_layer := CanvasLayer.new()
	inspect_layer.layer = 25
	add_child(inspect_layer)

	inspect_overlay = Control.new()
	inspect_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	inspect_overlay.visible = false
	inspect_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	inspect_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_close_card_inspect()
	)
	inspect_layer.add_child(inspect_overlay)

	var inspect_dim := ColorRect.new()
	inspect_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	inspect_dim.color = Color(0.02, 0.01, 0.03, 0.68)
	inspect_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_overlay.add_child(inspect_dim)

	var inspect_center := CenterContainer.new()
	inspect_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	inspect_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_overlay.add_child(inspect_center)

	var inspect_panel := PanelContainer.new()
	inspect_panel.theme_type_variation = &"OverlayPanel"
	inspect_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_center.add_child(inspect_panel)

	inspect_card_host = VBoxContainer.new()
	inspect_card_host.add_theme_constant_override("separation", 12)
	inspect_card_host.alignment = BoxContainer.ALIGNMENT_CENTER
	inspect_card_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_panel.add_child(inspect_card_host)

	# Turn order strip (top-center under top bar, above board)
	var to_panel := PanelContainer.new()
	to_panel.position = Vector2(560, 62)
	to_panel.size = Vector2(860, 40)
	hud_layer.add_child(to_panel)

	# Relics & Virtues badge strip (top-left under top bar)
	relics_bar = HBoxContainer.new()
	relics_bar.position = Vector2(20, 64)
	relics_bar.size = Vector2(520, 36)
	relics_bar.add_theme_constant_override("separation", 6)
	hud_layer.add_child(relics_bar)

	turn_order_bar = HBoxContainer.new()
	turn_order_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	turn_order_bar.add_theme_constant_override("separation", 10)
	to_panel.add_child(turn_order_bar)

	# Active powers strip (top-right under top bar so it never overlaps top hexes)
	powers_bar = HBoxContainer.new()
	powers_bar.position = Vector2(1440, 64)
	powers_bar.size = Vector2(520, 36)
	powers_bar.alignment = BoxContainer.ALIGNMENT_END
	powers_bar.add_theme_constant_override("separation", 8)
	powers_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(powers_bar)

	# Player status bar (bottom-left above energy/piles, shows Shield/Strength/Burn/Sin variety with tooltips)
	player_status_bar = HBoxContainer.new()
	player_status_bar.position = Vector2(26, 650)
	player_status_bar.size = Vector2(340, 34)
	player_status_bar.add_theme_constant_override("separation", 6)
	player_status_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(player_status_bar)

	# Choice card mode toggle bar (below the board, clear of hexes when hand collapses)
	choice_bar = HBoxContainer.new()
	choice_bar.position = Vector2(720, 686)
	choice_bar.size = Vector2(540, 40)
	choice_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	choice_bar.add_theme_constant_override("separation", 14)
	choice_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	choice_bar.visible = false
	hud_layer.add_child(choice_bar)

	choice_primary_btn = Button.new()
	choice_primary_btn.custom_minimum_size = Vector2(210, 38)
	choice_primary_btn.focus_mode = Control.FOCUS_NONE
	choice_primary_btn.pressed.connect(func(): _set_selected_mode(false))
	choice_bar.add_child(choice_primary_btn)

	choice_alt_btn = Button.new()
	choice_alt_btn.custom_minimum_size = Vector2(210, 38)
	choice_alt_btn.focus_mode = Control.FOCUS_NONE
	choice_alt_btn.pressed.connect(func(): _set_selected_mode(true))
	choice_bar.add_child(choice_alt_btn)

	# Hint label above hand (with subtle dark translucent pill so it stays legible over bottom hexes)
	var hint_pill := PanelContainer.new()
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.06, 0.03, 0.07, 0.80)
	hp_style.corner_radius_top_left = 10
	hp_style.corner_radius_top_right = 10
	hp_style.corner_radius_bottom_left = 10
	hp_style.corner_radius_bottom_right = 10
	hp_style.content_margin_left = 18
	hp_style.content_margin_right = 18
	hp_style.content_margin_top = 4
	hp_style.content_margin_bottom = 4
	hint_pill.add_theme_stylebox_override("panel", hp_style)
	hint_pill.position = Vector2(560, 646)
	hint_pill.size = Vector2(860, 34)
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(hint_pill)

	hint_label = Label.new()
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", 17)
	hint_label.modulate = Color(0.96, 0.90, 0.74)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.text = "Select a card below, then click a highlighted hex to play it."
	hint_pill.add_child(hint_label)

	# Bottom-left energy & MTG-style Draw/Discard piles
	var left_hud := VBoxContainer.new()
	left_hud.position = Vector2(26, 700)
	left_hud.add_theme_constant_override("separation", 6)
	hud_layer.add_child(left_hud)

	energy_label = Label.new()
	energy_label.theme_type_variation = &"HeaderLabel"
	energy_label.add_theme_font_size_override("font_size", 30)
	energy_label.modulate = Color(1.0, 0.82, 0.30)
	left_hud.add_child(energy_label)

	var piles_row := HBoxContainer.new()
	piles_row.add_theme_constant_override("separation", 10)
	left_hud.add_child(piles_row)

	draw_pile_widget = DeckPileWidget.new()
	draw_pile_widget.kind = DeckPileWidget.PileKind.DRAW
	piles_row.add_child(draw_pile_widget)

	discard_pile_widget = DeckPileWidget.new()
	discard_pile_widget.kind = DeckPileWidget.PileKind.DISCARD
	piles_row.add_child(discard_pile_widget)

	pile_label = Label.new()
	pile_label.add_theme_font_size_override("font_size", 15)
	pile_label.modulate = Color(0.82, 0.78, 0.74)
	left_hud.add_child(pile_label)

	# Bottom-right End Turn button (clean 24px right margin)
	end_turn_btn = Button.new()
	end_turn_btn.theme_type_variation = &"AccentButton"
	end_turn_btn.text = "End Turn"
	end_turn_btn.position = Vector2(1706, 784)
	end_turn_btn.custom_minimum_size = Vector2(190, 72)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	hud_layer.add_child(end_turn_btn)

	quick_turns_check = CheckBox.new()
	quick_turns_check.text = "Quick Turns"
	quick_turns_check.button_pressed = quick_turns
	quick_turns_check.position = Vector2(1706, 742)
	quick_turns_check.focus_mode = Control.FOCUS_NONE
	quick_turns_check.tooltip_text = "Speed up enemy turns and card preview holds."
	quick_turns_check.toggled.connect(func(on: bool): quick_turns = on)
	hud_layer.add_child(quick_turns_check)

	hand_toggle_btn = Button.new()
	hand_toggle_btn.theme_type_variation = &"SecondaryButton"
	hand_toggle_btn.text = "▼ Hide Hand"
	hand_toggle_btn.position = Vector2(1706, 868)
	hand_toggle_btn.custom_minimum_size = Vector2(190, 36)
	hand_toggle_btn.focus_mode = Control.FOCUS_NONE
	hand_toggle_btn.pressed.connect(func():
		_hand_manual_open = _hand_collapsed
		_set_hand_collapsed(not _hand_collapsed)
	)
	hud_layer.add_child(hand_toggle_btn)

	# Scrollable Played Cards History panel (right side, cleanly above Quick Turns)
	played_history_panel = PanelContainer.new()
	played_history_panel.position = Vector2(1600, 496)
	played_history_panel.size = Vector2(296, 232)
	hud_layer.add_child(played_history_panel)

	var ph_vbox := VBoxContainer.new()
	ph_vbox.add_theme_constant_override("separation", 6)
	played_history_panel.add_child(ph_vbox)

	var ph_hdr := Label.new()
	ph_hdr.text = "PLAYED CARDS"
	ph_hdr.add_theme_font_size_override("font_size", 13)
	ph_hdr.modulate = Color(0.95, 0.84, 0.58)
	ph_vbox.add_child(ph_hdr)

	played_history_scroll = ScrollContainer.new()
	played_history_scroll.custom_minimum_size = Vector2(276, 190)
	played_history_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	played_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ph_vbox.add_child(played_history_scroll)

	played_history_list = VBoxContainer.new()
	played_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	played_history_list.add_theme_constant_override("separation", 4)
	played_history_scroll.add_child(played_history_list)

func _process(delta: float) -> void:
	if _shake_strength > 0.1:
		_shake_strength = maxf(0.0, _shake_strength - delta * 42.0)
		hex_field.position = _base_board_pos + Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
	elif hex_field != null and hex_field.position != _base_board_pos:
		hex_field.position = _base_board_pos
	if _actor_spotlight != null and is_instance_valid(_actor_spotlight):
		var focus_unit: Unit = null
		if _active_intent_enemy != null and is_instance_valid(_active_intent_enemy) and _active_intent_enemy.hp > 0:
			focus_unit = _active_intent_enemy
		elif NetworkManager.is_multiplayer and coop_players.has(active_actor_peer):
			var ap: Player = coop_players[active_actor_peer]
			if is_instance_valid(ap) and ap.hp > 0:
				focus_unit = ap
		elif player != null and is_instance_valid(player) and player.hp > 0:
			focus_unit = player
		if focus_unit != null:
			_actor_spotlight.position = _actor_spotlight.position.lerp(focus_unit.position + Vector2(0, -14), minf(1.0, delta * 6.5))
			var target_col: Color = Color(1.0, 0.88, 0.56) if focus_unit.is_player else focus_unit.sin_color.lightened(0.25)
			_actor_spotlight.color = _actor_spotlight.color.lerp(target_col, minf(1.0, delta * 5.0))

func _setup_atmosphere() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _world_env == null or not is_instance_valid(_world_env):
		_world_env = WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_CANVAS
		env.glow_enabled = true
		env.glow_intensity = 0.42
		env.glow_strength = 0.85
		env.glow_bloom = 0.12
		env.glow_hdr_threshold = 0.92
		_world_env.environment = env
		add_child(_world_env)

	if _actor_spotlight == null or not is_instance_valid(_actor_spotlight):
		_actor_spotlight = PointLight2D.new()
		_actor_spotlight.texture = Unit.get_shared_radial_light_texture()
		_actor_spotlight.color = Color(1.0, 0.88, 0.58)
		_actor_spotlight.energy = 0.42
		_actor_spotlight.texture_scale = 2.6
		_actor_spotlight.position = Vector2(990, 390)
		add_child(_actor_spotlight)

	if _ambient_particles != null and is_instance_valid(_ambient_particles):
		_ambient_particles.queue_free()
	var sin_t: int = level.sin_type if level != null else Card.Sin.WRATH
	if _arena_backdrop == null or not is_instance_valid(_arena_backdrop):
		var bg_node := get_node_or_null("background") as TextureRect
		var bg_pool: Array[String] = []
		for p in [
			"res://assets/backgrounds/arena_cavern.jpg",
			"res://assets/backgrounds/arena_river.jpg",
			"res://assets/backgrounds/arena_cathedral.jpg",
		]:
			if ResourceLoader.exists(p):
				bg_pool.append(p)
		if bg_node != null and not bg_pool.is_empty():
			var chosen_bg: String = bg_pool[randi() % bg_pool.size()]
			var btex := load(chosen_bg) as Texture2D
			if btex != null:
				_arena_backdrop = bg_node
				_arena_backdrop.texture = btex
				_arena_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				_arena_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				_arena_backdrop.size = Vector2(1980, 1080)
				if ResourceLoader.exists("res://main_game/shaders/arena_backdrop.gdshader"):
					var bsh := load("res://main_game/shaders/arena_backdrop.gdshader") as Shader
					if bsh != null:
						var bmat := ShaderMaterial.new()
						bmat.shader = bsh
						_arena_backdrop.material = bmat
	if _arena_backdrop != null and _arena_backdrop.material is ShaderMaterial:
		var st_col: Color = Card.SIN_COLORS.get(sin_t, Color(0.88, 0.25, 0.30))
		(_arena_backdrop.material as ShaderMaterial).set_shader_parameter("sin_tint", st_col)
	var amb := CPUParticles2D.new()
	amb.z_index = -5
	amb.position = Vector2(990, 520)
	amb.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	amb.emission_rect_extents = Vector2(940, 480)
	amb.preprocess = 2.0
	var grad := Gradient.new()
	match sin_t:
		Card.Sin.WRATH:
			amb.amount = 42
			amb.lifetime = 3.2
			amb.direction = Vector2(0.15, -1.0)
			amb.spread = 22.0
			amb.gravity = Vector2(8.0, -18.0)
			amb.initial_velocity_min = 24.0
			amb.initial_velocity_max = 68.0
			amb.scale_amount_min = 2.0
			amb.scale_amount_max = 4.8
			grad.offsets = PackedFloat32Array([0.0, 0.3, 0.8, 1.0])
			grad.colors = PackedColorArray([Color(1.0, 0.72, 0.25, 0.0), Color(1.0, 0.46, 0.12, 0.65), Color(0.85, 0.18, 0.08, 0.40), Color(0.3, 0.08, 0.06, 0.0)])
		Card.Sin.LUST:
			amb.amount = 34
			amb.lifetime = 4.6
			amb.direction = Vector2(0.35, 0.65)
			amb.spread = 35.0
			amb.gravity = Vector2(12.0, 10.0)
			amb.initial_velocity_min = 14.0
			amb.initial_velocity_max = 36.0
			amb.scale_amount_min = 2.8
			amb.scale_amount_max = 5.5
			grad.offsets = PackedFloat32Array([0.0, 0.3, 0.8, 1.0])
			grad.colors = PackedColorArray([Color(0.98, 0.36, 0.68, 0.0), Color(0.95, 0.28, 0.58, 0.52), Color(0.75, 0.18, 0.46, 0.32), Color(0.5, 0.1, 0.3, 0.0)])
		Card.Sin.GLUTTONY:
			amb.amount = 36
			amb.lifetime = 4.2
			amb.direction = Vector2(0.0, -1.0)
			amb.spread = 40.0
			amb.gravity = Vector2(0, -10.0)
			amb.initial_velocity_min = 10.0
			amb.initial_velocity_max = 28.0
			amb.scale_amount_min = 2.6
			amb.scale_amount_max = 6.2
			grad.offsets = PackedFloat32Array([0.0, 0.35, 0.85, 1.0])
			grad.colors = PackedColorArray([Color(0.45, 0.86, 0.32, 0.0), Color(0.42, 0.82, 0.28, 0.48), Color(0.28, 0.55, 0.22, 0.28), Color(0.15, 0.3, 0.12, 0.0)])
		Card.Sin.ENVY:
			amb.amount = 36
			amb.lifetime = 3.8
			amb.direction = Vector2(-0.2, -0.8)
			amb.spread = 60.0
			amb.gravity = Vector2(0, -6.0)
			amb.initial_velocity_min = 12.0
			amb.initial_velocity_max = 32.0
			amb.scale_amount_min = 2.0
			amb.scale_amount_max = 4.5
			grad.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
			grad.colors = PackedColorArray([Color(0.32, 0.94, 0.80, 0.0), Color(0.42, 0.98, 0.86, 0.60), Color(0.20, 0.72, 0.62, 0.35), Color(0.1, 0.4, 0.38, 0.0)])
		Card.Sin.GREED:
			amb.amount = 38
			amb.lifetime = 4.0
			amb.direction = Vector2(0.1, 0.9)
			amb.spread = 35.0
			amb.gravity = Vector2(0, 8.0)
			amb.initial_velocity_min = 10.0
			amb.initial_velocity_max = 26.0
			amb.scale_amount_min = 2.0
			amb.scale_amount_max = 4.6
			grad.offsets = PackedFloat32Array([0.0, 0.3, 0.75, 1.0])
			grad.colors = PackedColorArray([Color(1.0, 0.88, 0.32, 0.0), Color(1.0, 0.84, 0.26, 0.62), Color(0.88, 0.64, 0.16, 0.34), Color(0.5, 0.35, 0.08, 0.0)])
		Card.Sin.SLOTH:
			amb.amount = 28
			amb.lifetime = 6.0
			amb.direction = Vector2(0.5, 0.2)
			amb.spread = 45.0
			amb.gravity = Vector2(2.0, 3.0)
			amb.initial_velocity_min = 5.0
			amb.initial_velocity_max = 14.0
			amb.scale_amount_min = 4.0
			amb.scale_amount_max = 9.0
			grad.offsets = PackedFloat32Array([0.0, 0.4, 0.85, 1.0])
			grad.colors = PackedColorArray([Color(0.58, 0.50, 0.82, 0.0), Color(0.54, 0.46, 0.78, 0.34), Color(0.40, 0.34, 0.62, 0.20), Color(0.25, 0.20, 0.42, 0.0)])
		_:
			# Pride: golden cathedral motes falling diagonally
			amb.amount = 36
			amb.lifetime = 4.8
			amb.direction = Vector2(0.28, 0.92)
			amb.spread = 18.0
			amb.gravity = Vector2(4.0, 6.0)
			amb.initial_velocity_min = 12.0
			amb.initial_velocity_max = 28.0
			amb.scale_amount_min = 2.2
			amb.scale_amount_max = 5.0
			grad.offsets = PackedFloat32Array([0.0, 0.3, 0.78, 1.0])
			grad.colors = PackedColorArray([Color(1.0, 0.94, 0.66, 0.0), Color(1.0, 0.90, 0.52, 0.58), Color(0.88, 0.72, 0.36, 0.30), Color(0.5, 0.38, 0.18, 0.0)])
	amb.color_ramp = grad
	amb.emitting = true
	add_child(amb)
	_ambient_particles = amb

func _trigger_screen_shake(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)

func _setup_combat() -> void:
	if level != null and level.is_boss and not GameStateNode.is_tutorial_mode and not NetworkManager.is_multiplayer and not GameStateNode.boss_retry_used:
		GameStateNode.capture_boss_start_snapshot()
	for c in units_container.get_children():
		c.queue_free()
	enemies.clear()
	_clear_played_history()

	var board_radius: int = level.board_radius if level else 3
	hex_field.hex_size = 52.0
	hex_field.theme_accent = Card.SIN_COLORS.get(level.sin_type if level else Card.Sin.LUST, Color(0.88, 0.25, 0.6))
	hex_field.generate_board(board_radius)
	_setup_atmosphere()

	# Spawn player(s)
	var player_scene: PackedScene = load("res://main_game/game_elements/Player.tscn")
	coop_players.clear()
	var reserved: Array[Vector2i] = []
	var hp_scale := 1.0
	var dmg_scale := 1.0
	if NetworkManager.is_multiplayer and NetworkManager.roster.size() > 0:
		var peer_ids := NetworkManager.get_ordered_peer_ids()
		var local_pid := multiplayer.get_unique_id()
		for i in range(peer_ids.size()):
			var pid: int = peer_ids[i]
			var p := player_scene.instantiate() as Player
			p.board = hex_field
			p.board_pos = COOP_SPAWN_CELLS[i % COOP_SPAWN_CELLS.size()]
			var char_id := NetworkManager.get_peer_character_id(pid)
			var display := "%s (%s)" % [NetworkManager.get_peer_display_name(pid), char_id]
			p.configure_for_class(display, char_id, pid == local_pid)
			if pid != local_pid and NetworkManager.peer_run_hp.has(pid):
				var hp_info: Dictionary = NetworkManager.peer_run_hp[pid]
				p.max_hp = maxi(1, int(hp_info.get("max_hp", p.max_hp)))
				p.hp = clampi(int(hp_info.get("hp", p.hp)), 0, p.max_hp)
				p.strength = int(hp_info.get("strength", p.strength))
				p.queue_redraw()
			p.died.connect(_on_unit_died)
			units_container.add_child(p)
			coop_players[pid] = p
			reserved.append(p.board_pos)
			if pid == local_pid or player == null:
				player = p
		active_actor_peer = peer_ids[0]
		hp_scale = 1.0 + 0.55 * float(maxi(0, peer_ids.size() - 1))
		dmg_scale = 1.0 + 0.25 * float(maxi(0, peer_ids.size() - 1))
	else:
		player = player_scene.instantiate() as Player
		player.board = hex_field
		player.board_pos = Vector2i(-2, 0)
		player.base_turn_weight = GameStateNode.base_turn_weight
		player.died.connect(_on_unit_died)
		units_container.add_child(player)
		reserved.append(player.board_pos)
		active_actor_peer = 1

	# Spawn enemies (re-seed deterministically in co-op so every peer gets identical enemy decks & starting hands)
	if NetworkManager.is_multiplayer and NetworkManager.active_coop_seed != 0:
		seed(NetworkManager.active_coop_seed + 17)
	var unit_scene: PackedScene = load("res://main_game/game_elements/Unit.tscn")
	var cfgs: Array = level.enemy_configs if level != null else []
	for cfg in cfgs:
		var enemy := unit_scene.instantiate() as Unit
		units_container.add_child(enemy)
		enemy.setup_from_config(cfg, hex_field)
		if hp_scale > 1.0:
			enemy.max_hp = roundi(float(enemy.max_hp) * hp_scale)
			enemy.hp = enemy.max_hp
		if dmg_scale > 1.0:
			enemy.attack_damage = roundi(float(enemy.attack_damage) * dmg_scale)
		enemy.died.connect(_on_unit_died)
		enemies.append(enemy)
		if enemy.is_large_boss():
			GameStateNode.record_boss_seen(enemy.unit_name)
			if not hex_field.can_unit_occupy(enemy, enemy.board_pos):
				# Nudge anchor inward so all 4 footprint hexes fit cleanly on the board
				for q in range(-1, 3):
					for r in range(-1, 2):
						var cand := Vector2i(q, r)
						if hex_field.can_unit_occupy(enemy, cand):
							enemy.board_pos = cand
							hex_field.register_unit(enemy, cand)
							enemy.position = enemy.get_visual_position(hex_field, cand)
							break
					if hex_field.can_unit_occupy(enemy, enemy.board_pos):
						break
			for fc in enemy.get_footprint_cells():
				reserved.append(fc)
		else:
			if not hex_field.can_unit_occupy(enemy, enemy.board_pos):
				var best_cand := enemy.board_pos
				var best_dist := 999999
				for c in hex_field.cells.keys():
					if hex_field.can_unit_occupy(enemy, c):
						var d := hex_field.hex_distance(enemy.board_pos, c)
						if d < best_dist:
							best_dist = d
							best_cand = c
				if best_dist < 999999:
					enemy.board_pos = best_cand
					hex_field.register_unit(enemy, best_cand)
					enemy.position = enemy.get_visual_position(hex_field, best_cand)
			reserved.append(enemy.board_pos)

	# Apply bespoke handcrafted map layout on ALL peers when present (slightly wider for 3-4p co-op); otherwise host generates 3-4 semi-random hazards
	var extra_hazards := 2 if GameStateNode.has_virtue(&"virtue_serenity") else 0
	var has_layout := level != null and not level.map_layout.is_empty()
	var p_count := maxi(1, NetworkManager.roster.size()) if NetworkManager.is_multiplayer else 1
	if has_layout:
		hex_field.apply_map_layout(level.map_layout, reserved, p_count)
	if NetworkManager.is_multiplayer:
		if NetworkManager.is_host:
			if not has_layout:
				hex_field.generate_hazards(randi_range(3, 4) + extra_hazards, reserved)
			var hdata: Array = []
			for cell_k in hex_field.tile_objects.keys():
				hdata.append([cell_k, int(hex_field.tile_objects[cell_k])])
			NetworkManager.sync_hazards(hdata)
	elif not has_layout and not (GameStateNode.is_tutorial_mode and (GameStateNode.tutorial_kind == "turn_order" or GameStateNode.tutorial_kind == "mp_targeting")):
		hex_field.generate_hazards(randi_range(3, 4) + extra_hazards, reserved)

	# Build draw pile from deep duplicates so combat-only changes (e.g. weight) don't persist
	draw_pile.clear()
	for card in GameStateNode.deck:
		draw_pile.append(card.duplicate(true) as Card)
	if GameStateNode.has_virtue(&"virtue_penance"):
		draw_pile.append(CardLibrary.create_burden())
		draw_pile.append(CardLibrary.create_burden())
	if GameStateNode.has_relic(&"iron_shackle"):
		draw_pile.append(CardLibrary.create_burden())
	draw_pile.shuffle()
	current_hand.clear()
	discard_pile.clear()

	# Initialize weight-based turn order (both player and enemies use deck/hand weight)
	turn_number = 0
	_local_first_turn_done = false
	_last_crumble_turn = 0
	combat_over = false
	active_powers.clear()
	_combat_temp_hp_granted = 0
	_saved_energy_for_next_turn = 0
	double_next_card = false
	next_card_discount = 0
	_extra_turn_queued = false
	max_energy = 3 + (1 if GameStateNode.has_relic(&"sunless_elixir") else 0)
	if GameStateNode.has_relic(&"feather_charm") and is_instance_valid(player):
		player.base_turn_weight = maxi(1, player.base_turn_weight - 1)
	if GameStateNode.has_virtue(&"virtue_austerity") and is_instance_valid(player):
		player.base_turn_weight += 1
	var start_draw := 5
	if GameStateNode.has_relic(&"tattered_tome"):
		start_draw += 1
	if GameStateNode.has_relic(&"prism_of_envy"):
		var sin_types: Dictionary = {}
		for dc in GameStateNode.deck:
			for s in dc.sins:
				sin_types[s] = true
		if sin_types.size() >= 3:
			start_draw += 1
	if GameStateNode.has_virtue(&"virtue_temperance"):
		start_draw = maxi(3, start_draw - 1)
	draw_cards(start_draw)
	_apply_combat_start_relics_and_virtues()
	_turn_seq_counter = 0
	_last_card_cost = -1
	_last_card_sins.clear()
	_initial_weights_applied.clear()
	_waiting_for_initial_weights = false
	if NetworkManager.is_multiplayer and coop_players.size() > 0:
		var ordered := NetworkManager.get_ordered_peer_ids()
		var tie_rng := RandomNumberGenerator.new()
		tie_rng.seed = (NetworkManager.active_coop_seed + 91) if NetworkManager.active_coop_seed != 0 else hash(ordered)
		var tie_order: Array = ordered.duplicate()
		for i in range(tie_order.size() - 1, 0, -1):
			var j := tie_rng.randi_range(0, i)
			var tmp = tie_order[i]
			tie_order[i] = tie_order[j]
			tie_order[j] = tmp
		for i in range(ordered.size()):
			var pid: int = ordered[i]
			var cp: Player = coop_players[pid]
			cp.turn_order_value = cp.base_turn_weight
			cp.last_turn_seq = -100 + tie_order.find(pid)
		_waiting_for_initial_weights = true
	else:
		player.turn_order_value = player.base_turn_weight + _get_hand_weight()
		player.last_turn_seq = -100
	for i in range(enemies.size()):
		enemies[i].turn_order_value = enemies[i].base_turn_weight + enemies[i].get_enemy_hand_weight() + i
		enemies[i].last_turn_seq = -50 + i
	if GameStateNode.is_tutorial_mode and GameStateNode.tutorial_kind == "turn_order":
		_apply_turn_order_tutorial_setup()
	elif GameStateNode.is_tutorial_mode and GameStateNode.tutorial_kind == "mp_targeting":
		_apply_mp_targeting_tutorial_setup()
	if NetworkManager.is_multiplayer and coop_players.size() > 0:
		_placement_phase = true
		is_player_turn = false
		end_turn_btn.disabled = not NetworkManager.is_host
		end_turn_btn.text = "Start Fight" if NetworkManager.is_host else "Waiting..."
		_refresh_placement_highlights()
		hint_label.text = "Placement: Click any highlighted left-half hex to position your hero.%s" % (" Click 'Start Fight' when ready." if NetworkManager.is_host else " Waiting for host to start.")
		_refresh_hud()
	else:
		_placement_phase = false
		_refresh_hud()
		call_deferred("_advance_turn_order")

func _get_hand_weight() -> int:
	var invert := GameStateNode.has_relic(&"broken_pendulum")
	var total := 0
	for c in current_hand:
		if c != null:
			if invert:
				if c.weight >= 3:
					total += 0
				elif c.weight <= 1:
					total += 3
				else:
					total += c.weight
			else:
				total += c.weight
	return total

func _start_player_turn(redraw_hand: bool = true) -> void:
	if combat_over:
		return
	_pending_move_steps = 0
	_pending_move_card = null
	_pending_move_use_alt = false
	_move_step_in_flight = false
	_clear_followup()
	is_player_turn = true
	_set_active_turn_unit(player)
	sins_played_this_turn = 0
	unique_sins_this_turn.clear()
	_sin_variety_triggered_this_turn = false
	_exec_coin_triggered_this_turn = false
	_pact_next_atk_bonus = 0
	energy = max_energy + _saved_energy_for_next_turn
	_saved_energy_for_next_turn = 0
	double_next_card = false
	next_card_discount = 0
	if not _local_first_turn_done:
		_local_first_turn_done = true
		if GameStateNode.has_relic(&"spark_of_dawn"):
			energy += 2
		if GameStateNode.has_relic(&"midas_coin") and GameStateNode.souls >= 40:
			energy += 1
		if GameStateNode.has_relic(&"cursed_coin"):
			energy += 1
		if GameStateNode.has_relic(&"broken_pendulum"):
			energy += 1
		if GameStateNode.has_virtue(&"virtue_asceticism"):
			energy = maxi(1, energy - 1)
	if turn_number > 5 and _last_crumble_turn < turn_number:
		_advance_arena_crumble()
	if player != null and is_instance_valid(player):
		player.reset_shield()
		player.tick_turn_statuses()
		if GameStateNode.has_relic(&"dancers_anklet") or GameStateNode.has_relic(&"worn_sandals"):
			player.hexes_moved_this_turn += 1
		if GameStateNode.has_relic(&"sanguine_vat"):
			player.temp_hp += 4
		if GameStateNode.has_relic(&"martyrs_bell") and player.taunt > 0:
			player.add_shield(3)
		if GameStateNode.has_relic(&"slippery_heel"):
			player.elusive += 1
		player.tick_burn()
		if combat_over:
			return
		# Trigger start-of-turn Powers
		var shd_p: int = active_powers.get(AddPowerEffect.PowerType.SHIELD_EACH_TURN, 0)
		if shd_p > 0:
			player.add_shield(shd_p)
		var heal_p: int = active_powers.get(AddPowerEffect.PowerType.HEAL_EACH_TURN, 0)
		if heal_p > 0:
			player.heal(heal_p)
	var en_p: int = active_powers.get(AddPowerEffect.PowerType.ENERGY_EACH_TURN, 0)
	if en_p > 0:
		energy += en_p
	if redraw_hand:
		var needed := maxi(0, TARGET_HAND_SIZE - current_hand.size())
		if needed > 0:
			draw_cards(needed)
		else:
			hand.display_hand(current_hand, energy)
	else:
		hand.display_hand(current_hand, energy)
	var draw_p: int = active_powers.get(AddPowerEffect.PowerType.DRAW_EACH_TURN, 0)
	if GameStateNode.has_relic(&"black_candle"):
		draw_p += 1
	if GameStateNode.has_relic(&"loom_of_fate"):
		draw_p += 1
	if draw_p > 0:
		draw_cards(draw_p)
	if GameStateNode.has_relic(&"loom_of_fate"):
		_open_loom_discard_picker()
	var move_p: int = active_powers.get(AddPowerEffect.PowerType.FREE_MOVE_EACH_TURN, 0)
	if move_p > 0:
		var free_step := CardLibrary.make_card("Fleet Step", 0, [Card.Sin.LUST], [Fx.move(move_p)], "Born of momentum.", "Common", &"fleet_step", 0)
		free_step.exhaust = true
		current_hand.append(free_step)
		_turn_temp_cards.append(free_step)
		hand.display_hand(current_hand, energy)
	end_turn_btn.disabled = false
	GameStateNode.record_stat("turns_taken", 1)
	hint_label.text = "Turn %d (Hand Wt %d) — Select a card and click a highlighted hex." % [turn_number, _get_hand_weight()]
	if NetworkManager.is_multiplayer and is_instance_valid(player):
		NetworkManager.sync_local_player_combat_stats(_collect_local_combat_stats())
	_refresh_hud()
	EventBus.turn_changed.emit(true, turn_number)

func draw_cards(count: int) -> void:
	var drawn := 0
	for _i in range(count):
		if draw_pile.is_empty():
			if discard_pile.is_empty():
				break
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			draw_pile.shuffle()
		if draw_pile.size() > 0:
			current_hand.append(draw_pile.pop_back())
			drawn += 1
	if drawn > 0 and sfx != null:
		sfx.play("draw")
	hand.can_play_turn = (is_player_turn and not combat_over and not _placement_phase)
	hand.cost_discount = next_card_discount
	hand.display_hand(current_hand, energy)
	_refresh_hud()

func add_energy(amount: int) -> void:
	energy += amount
	hand.update_energy(energy)
	_refresh_hud()

func register_end_of_turn_weight_delta(card: Card, delta: int) -> void:
	if card != null and delta != 0:
		_turn_weight_reverts.append({"card": card, "delta": delta})

func register_end_of_turn_strength_delta(unit: Unit, delta: int) -> void:
	if unit != null and delta != 0:
		_turn_strength_reverts.append({"unit": unit, "delta": delta})

func add_run_strength(delta: int) -> void:
	GameStateNode.bonus_strength += delta

func add_run_card_weight(card_id: StringName, delta: int) -> void:
	if card_id == &"" or delta == 0:
		return
	for c in GameStateNode.deck:
		if c != null and c.get_effective_id() == card_id:
			c.weight = maxi(0, c.weight + delta)
			break

func _apply_end_of_turn_reverts() -> void:
	for entry in _turn_weight_reverts:
		var c: Card = entry["card"]
		if c != null:
			c.weight = maxi(0, c.weight + int(entry["delta"]))
	_turn_weight_reverts.clear()

	for entry in _turn_strength_reverts:
		var u = entry["unit"]
		if is_instance_valid(u):
			u.strength += int(entry["delta"])
			u.queue_redraw()
	_turn_strength_reverts.clear()

	if _turn_temp_cards.size() > 0:
		for temp_card in _turn_temp_cards:
			current_hand.erase(temp_card)
			draw_pile.erase(temp_card)
			discard_pile.erase(temp_card)
		_turn_temp_cards.clear()

func grant_temp_hp(target: Unit, amount: int) -> void:
	if target == null or not is_instance_valid(target) or amount <= 0:
		return
	target.max_hp += amount
	target.hp += amount
	if target == player:
		_combat_temp_hp_granted += amount
	target.queue_redraw()
	_refresh_hud()

func exhaust_cards_from_hand(count: int, exclude_card: Card = null) -> int:
	var removed := 0
	var removed_names: Array[String] = []
	for _i in range(count):
		var candidates: Array[int] = []
		for idx in range(current_hand.size()):
			var c := current_hand[idx]
			if c != null and c != exclude_card:
				candidates.append(idx)
		if candidates.is_empty():
			break
		var pick_idx: int = candidates[randi() % candidates.size()]
		removed_names.append(current_hand[pick_idx].name)
		current_hand.remove_at(pick_idx)
		removed += 1
	if removed > 0:
		if sfx != null:
			sfx.play("devour")
		hint_label.text = "Devoured: %s" % ", ".join(removed_names)
		if GameStateNode.has_relic(&"silver_fork") and is_instance_valid(player):
			player.heal(2 * removed)
		if GameStateNode.has_relic(&"alchemists_maw") and is_instance_valid(player):
			player.add_shield(5 * removed)
		if GameStateNode.has_relic(&"charred_rosary") and is_instance_valid(player):
			player.temp_hp += 4 * removed
		if GameStateNode.has_relic(&"ash_urn") and enemies.size() > 0:
			var tgt: Unit = enemies[randi() % enemies.size()]
			if is_instance_valid(tgt) and tgt.hp > 0:
				tgt.take_damage(5 * removed)
		for _e_i in range(removed):
			_trigger_enemies_on_exhaust()
		hand.display_hand(current_hand, energy)
		_refresh_hud()
	return removed

func _trigger_enemies_on_exhaust() -> void:
	for e in enemies:
		if is_instance_valid(e) and e.hp > 0 and e.buff_on_exhaust:
			e.strength += 2
			e.add_shield(6)
			e.queue_redraw()
			hint_label.text = "%s profits from your exhaustion (+2 STR, +6 SHD)!" % e.unit_name

func _apply_unplayed_obsession_penalties() -> void:
	if not is_instance_valid(player) or player.hp <= 0:
		return
	var unplayed := 0
	for c in current_hand:
		if c != null and c.get_effective_id() == &"obsession":
			unplayed += 1
	if unplayed > 0:
		player.take_damage(4 * unplayed)
		var enraged_names: Array[String] = []
		for e in enemies:
			if is_instance_valid(e) and e.hp > 0 and e.enrage_on_obsession:
				e.strength += 2 * unplayed
				e._spawn_floating_text("+%d STR!" % (2 * unplayed), Color(1.0, 0.44, 0.72))
				e.queue_redraw()
				enraged_names.append(e.unit_name)
		if enraged_names.is_empty():
			hint_label.text = "Unplayed Obsession dealt %d damage!" % (4 * unplayed)
		else:
			hint_label.text = "Unplayed Obsession dealt %d damage & fed %s (+%d STR)!" % [4 * unplayed, enraged_names[0], 2 * unplayed]

func _apply_combat_start_relics_and_virtues() -> void:
	if is_instance_valid(player):
		if GameStateNode.has_relic(&"gilded_mirror") and GameStateNode.corruption <= 0:
			player.strength += 1
		if GameStateNode.has_relic(&"crown_unbowed"):
			player.strength += 1
			player.taunt += 1
		if GameStateNode.has_relic(&"barbed_rosary"):
			player.thorns += 3
		if GameStateNode.has_relic(&"iron_rose"):
			player.thorns += 5
		if GameStateNode.has_relic(&"bloated_chalice"):
			player.temp_hp += 8
		if GameStateNode.has_relic(&"fat_of_lamb"):
			player.temp_hp += 14
		if GameStateNode.has_relic(&"brass_horn"):
			player.taunt += 2
			player.add_shield(6)
		if GameStateNode.has_relic(&"silk_ribbon"):
			player.elusive += 1
		if GameStateNode.has_relic(&"obsidian_buckler"):
			player.add_shield(6)
		if GameStateNode.has_relic(&"stone_idol"):
			player.add_shield(12)
		if GameStateNode.has_relic(&"phoenix_wick"):
			player.add_shield(5)
		if GameStateNode.has_relic(&"bloody_whetstone"):
			player.strength += 1
		if GameStateNode.has_relic(&"iron_knuckles"):
			player.strength += 2
			register_end_of_turn_strength_delta(player, -2)
		if GameStateNode.has_relic(&"amber_pendant"):
			player.strength += 1
			player.add_shield(4)
		if GameStateNode.has_relic(&"gilded_armor"):
			player.add_shield(18)
			player.thorns += 2
		if GameStateNode.has_relic(&"millstone_relic") and _get_hand_weight() >= 10:
			player.add_shield(10)
		if GameStateNode.has_virtue(&"virtue_scourge"):
			player.vulnerable += 1
		if GameStateNode.has_relic(&"wretched_brand"):
			player.vulnerable += 1
		if GameStateNode.has_relic(&"brand_of_lilith"):
			player.elusive += 1
			player.hexes_moved_this_turn += 1
		if GameStateNode.has_relic(&"glutton_tooth"):
			player.temp_hp += 10
		if GameStateNode.has_relic(&"ember_heart"):
			player.strength += 1
		if GameStateNode.has_relic(&"sloth_pillow"):
			player.add_shield(10)
			player.thorns += 2
		if GameStateNode.has_relic(&"hubris_signet"):
			player.taunt += 2
			player.strength += 1
		if GameStateNode.has_relic(&"ash_crown"):
			player.thorns += 3
		if GameStateNode.has_relic(&"gravity_anchor"):
			player.bonus_range += 1
		if hand != null:
			hand.bonus_range = player.bonus_range

	# Enemy-facing Relics & Virtues (Host-authoritative in co-op so enemy stats never diverge on Turn 0)
	if GameStateNode.has_virtue(&"virtue_zeal") and is_instance_valid(player):
		player.add_burn(3)
	if NetworkManager.is_multiplayer and not NetworkManager.is_host:
		return
	var highest_hp_enemy: Unit = null
	var closest_enemy: Unit = null
	var closest_d := 99999
	for e in enemies:
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		if GameStateNode.has_virtue(&"virtue_chastity"):
			e.max_hp = int(round(float(e.max_hp) * 1.2))
			e.hp = e.max_hp
		if GameStateNode.has_virtue(&"virtue_patience"):
			e.add_shield(5)
		if GameStateNode.has_virtue(&"virtue_humility"):
			e.strength += 2
			e.attack_damage += 2
		if GameStateNode.has_virtue(&"virtue_diligence"):
			e.base_turn_weight = maxi(1, e.base_turn_weight - 1)
		if GameStateNode.has_virtue(&"virtue_martyrdom"):
			e.thorns += 2
		if GameStateNode.has_virtue(&"virtue_vigilance"):
			e.bonus_range += 1
			e.attack_range += 1
		if GameStateNode.has_virtue(&"virtue_mercy"):
			e.add_shield(8)
		if GameStateNode.has_virtue(&"virtue_fortitude") and e.enemy_tier >= Unit.EnemyTier.ELITE:
			e.temp_hp += 12
			e.strength += 2
		if GameStateNode.has_relic(&"tinderbox_ring"):
			e.add_burn(1)
		if GameStateNode.has_relic(&"brimstone_censer"):
			e.add_burn(2)
		if GameStateNode.has_relic(&"whetstone_envy") or GameStateNode.has_relic(&"envy_mirror"):
			e.vulnerable += 1
		if highest_hp_enemy == null or e.max_hp > highest_hp_enemy.max_hp:
			highest_hp_enemy = e
		if is_instance_valid(player):
			var d := hex_field.hex_distance(player.board_pos, e.board_pos)
			if d < closest_d:
				closest_d = d
				closest_enemy = e
	if GameStateNode.has_relic(&"jagged_fang") and is_instance_valid(highest_hp_enemy):
		highest_hp_enemy.vulnerable += 2
	if GameStateNode.has_relic(&"cracked_spyglass") and is_instance_valid(closest_enemy):
		closest_enemy.vulnerable += 1
	if GameStateNode.has_relic(&"phoenix_wick") and is_instance_valid(closest_enemy):
		closest_enemy.add_burn(1)
	if GameStateNode.has_relic(&"ember_heart") and is_instance_valid(closest_enemy):
		closest_enemy.add_burn(1)
	if GameStateNode.has_virtue(&"virtue_grace") and is_instance_valid(highest_hp_enemy):
		highest_hp_enemy.elusive += 1
	if GameStateNode.has_virtue(&"virtue_justice") and is_instance_valid(closest_enemy):
		closest_enemy.strength += 1
		closest_enemy.add_shield(4)

func get_hexes_moved_this_turn() -> int:
	return player.hexes_moved_this_turn if is_instance_valid(player) else 0

func _pick_elusive_cell(enemy_pos: Vector2i, target_player: Unit) -> Vector2i:
	var adj := _get_adjacent_walkable_cells(target_player.board_pos)
	if adj.is_empty():
		return target_player.board_pos
	var best_cell := adj[0]
	var best_dist := hex_field.hex_distance(best_cell, enemy_pos)
	for c in adj:
		var d := hex_field.hex_distance(c, enemy_pos)
		if d > best_dist:
			best_dist = d
			best_cell = c
	return best_cell

func _try_trigger_elusive(enemy: Unit, target_player: Unit) -> bool:
	if not is_instance_valid(enemy) or not is_instance_valid(target_player) or target_player.hp <= 0:
		return false
	if target_player.elusive <= 0:
		return false
	if hex_field.hex_distance(enemy.board_pos, target_player.board_pos) != 1:
		return false
	var best_cell := _pick_elusive_cell(enemy.board_pos, target_player)
	if best_cell == target_player.board_pos:
		return false
	target_player.elusive -= 1
	target_player.move_to_cell(best_cell)
	target_player.hexes_moved_this_turn += 1
	hex_field._apply_hazard_on_entry(target_player, best_cell)
	if sfx != null:
		sfx.play("move")
	hint_label.text = "Elusive! %s slipped away from %s!" % [target_player.unit_name, enemy.unit_name]
	_refresh_hud()
	return true

func add_power(power_type: int, amount: int, _duration: int = Effect.Duration.THIS_COMBAT) -> void:
	active_powers[power_type] = active_powers.get(power_type, 0) + amount
	_refresh_hud()

func add_stolen_card_to_hand(card: Card) -> void:
	if card == null:
		return
	if active_powers.get(AddPowerEffect.PowerType.FREE_STOLEN_CARDS, 0) > 0:
		card.cost = 0
		card.weight = 0
	current_hand.append(card)
	hand.display_hand(current_hand, energy)
	_refresh_hud()

func trigger_enemy_betrayal(actor: Unit) -> bool:
	if actor == null or not is_instance_valid(actor) or actor.hp <= 0 or actor.is_player:
		return false
	var target: Unit = null
	var best_dist := 9999
	for other in enemies:
		if not is_instance_valid(other) or other.hp <= 0 or other == actor:
			continue
		var d := hex_field.hex_distance(actor.board_pos, other.board_pos)
		if d < best_dist:
			best_dist = d
			target = other
	if target == null:
		return false
	var dist := hex_field.hex_distance(actor.board_pos, target.board_pos)
	if dist > actor.attack_range:
		var step_cell := _find_best_step_toward(actor.board_pos, target.board_pos)
		if step_cell != actor.board_pos:
			actor.move_to_cell(step_cell)
			dist = hex_field.hex_distance(actor.board_pos, target.board_pos)
	if dist <= actor.attack_range and is_instance_valid(target) and target.hp > 0:
		target.take_damage(actor.attack_damage)
		_refresh_hud()
	return true

func add_card_to_pile(
	card_id: StringName,
	destination: int,
	count: int = 1,
	duration: int = Effect.Duration.THIS_COMBAT
) -> int:
	var added := 0
	for _i in range(count):
		var card := CardLibrary.get_card_by_id(card_id)
		if card == null:
			break
		match destination:
			AddCardEffect.Destination.DECK:
				draw_pile.append(card)
			AddCardEffect.Destination.DISCARD:
				discard_pile.append(card)
			_:
				current_hand.append(card)
		if duration == Effect.Duration.THIS_TURN:
			_turn_temp_cards.append(card)
		elif duration == Effect.Duration.THIS_RUN:
			var permanent := CardLibrary.get_card_by_id(card_id)
			if permanent != null:
				GameStateNode.add_card_to_deck(permanent)
		added += 1
	if added > 0:
		if destination == AddCardEffect.Destination.DECK:
			draw_pile.shuffle()
		elif destination == AddCardEffect.Destination.HAND:
			hand.display_hand(current_hand, energy)
		_refresh_hud()
	return added

func _discard_hand() -> void:
	for c in current_hand:
		discard_pile.append(c)
	current_hand.clear()
	_clear_selection()

func _on_card_clicked(card_ui: CardUI, card: Card) -> void:
	if not is_player_turn or combat_over:
		return
	if card == null:
		return
	if GameStateNode.has_relic(&"gravity_anchor") and card.is_movement_card():
		hint_label.text = "Gravity Anchor prevents playing Movement cards!"
		return
	var eff_cost := maxi(0, card.cost - next_card_discount)
	if eff_cost > energy:
		hint_label.text = "Not enough Energy for %s (needs %d)." % [card.name, eff_cost]
		return
	if selected_card_ui == card_ui:
		_clear_selection()
		return

	# Do not accidentally end ongoing movement or follow-up aiming if the player clicks a card
	if _pending_move_steps > 0:
		hint_label.text = "Move (%d step%s left): Click a blue hex to step, or click your hero to finish moving." % [
			_pending_move_steps,
			"" if _pending_move_steps == 1 else "s",
		]
		return
	if _pending_followup_card != null:
		hint_label.text = "%s: Aim the follow-up effect (click a highlighted hex, or click your hero to skip)." % _pending_followup_card.name
		return

	selected_card_ui = card_ui
	selected_card = card
	selected_use_alt = false
	if sfx != null:
		sfx.play("select")
	hand.select_card_ui(card_ui)
	_update_choice_bar(card)
	_compute_and_show_targets(card)
	# Auto-cast pure self-target cards immediately on click (skip choice cards so Tab/alt stays usable)
	if not card.has_alt_choice() and is_instance_valid(player) and card.get_highlight_kind_for_mode(false) == &"self":
		if valid_target_cells.size() == 1 and valid_target_cells.has(player.board_pos):
			_on_hex_clicked(player.board_pos)
			return
	if not _hand_manual_open:
		_set_hand_collapsed(true)

func _set_selected_mode(use_alt: bool) -> void:
	if selected_card == null or not selected_card.has_alt_choice():
		return
	selected_use_alt = use_alt
	_update_choice_bar(selected_card)
	_compute_and_show_targets(selected_card)

func _update_choice_bar(card: Card) -> void:
	if card == null or not card.has_alt_choice():
		choice_bar.visible = false
		return
	choice_bar.visible = true
	choice_primary_btn.text = ("▶ " if not selected_use_alt else "") + "Primary"
	choice_primary_btn.theme_type_variation = &"AccentButton" if not selected_use_alt else &"SecondaryButton"
	choice_alt_btn.text = ("▶ " if selected_use_alt else "") + card.get_alt_button_label()
	choice_alt_btn.theme_type_variation = &"AccentButton" if selected_use_alt else &"SecondaryButton"

func _get_adjacent_walkable_cells(origin: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in HexField.DIRS:
		var n := origin + d
		if hex_field.has_cell(n) and not hex_field.is_cell_occupied(n) and not hex_field.is_blocking_object(n):
			out.append(n)
	return out

func _show_step_move_highlights() -> void:
	valid_target_cells.clear()
	var adj := _get_adjacent_walkable_cells(player.board_pos)
	for c in adj:
		valid_target_cells[c] = true
	var self_cells: Array[Vector2i] = [player.board_pos]
	valid_target_cells[player.board_pos] = true
	hex_field.set_highlights(adj, [], self_cells)
	if not _hand_manual_open:
		_set_hand_collapsed(true)
	hint_label.text = "Move (%d step%s left): Click an adjacent blue hex, or click your hero to finish moving." % [
		_pending_move_steps,
		"" if _pending_move_steps == 1 else "s",
	]

func _clear_followup() -> void:
	_pending_followup_card = null
	_pending_followup_use_alt = false
	_pending_followup_ctx = {}

func _begin_followup_targeting() -> void:
	if _pending_followup_card == null or not is_instance_valid(player) or player.hp <= 0 or combat_over:
		_clear_followup()
		_clear_selection()
		return
	var card := _pending_followup_card
	var use_alt := _pending_followup_use_alt
	valid_target_cells.clear()
	var cells := card.get_followup_valid_cells(player, hex_field, use_alt)
	if cells.is_empty():
		var cname := card.name
		_clear_followup()
		_clear_selection()
		hint_label.text = "%s: No valid targets in range from new position." % cname
		return
	for c in cells:
		valid_target_cells[c] = true
	var kind := card.get_followup_highlight_kind(use_alt)
	var attack_cells: Array[Vector2i] = []
	var self_cells: Array[Vector2i] = []
	if kind == &"attack":
		attack_cells = cells
		self_cells.append(player.board_pos)
	else:
		self_cells = cells
	hex_field.set_highlights([], attack_cells, self_cells)
	if not _hand_manual_open:
		_set_hand_collapsed(true)
	hint_label.text = "%s: Aim follow-up effect (click a highlighted hex, or click your hero to skip)." % card.name

func _finish_pending_move() -> void:
	_pending_move_steps = 0
	_pending_move_card = null
	_pending_move_use_alt = false
	_move_step_in_flight = false
	if _pending_followup_card != null:
		_begin_followup_targeting()
	else:
		_clear_selection()

func _compute_and_show_targets(card: Card) -> void:
	valid_target_cells.clear()
	var max_r := card.get_max_range_for_mode(selected_use_alt)
	var kind := card.get_highlight_kind_for_mode(selected_use_alt)
	var cells: Array[Vector2i] = []
	if kind == &"move":
		cells = _get_adjacent_walkable_cells(player.board_pos)
	else:
		cells = card.get_valid_cells_for_mode(player, hex_field, selected_use_alt)
	for c in cells:
		valid_target_cells[c] = true

	var move_cells: Array[Vector2i] = []
	var attack_cells: Array[Vector2i] = []
	var self_cells: Array[Vector2i] = []

	match kind:
		&"move":
			move_cells = cells
			if max_r > 1:
				hint_label.text = "%s: Click an adjacent blue hex to step (%d steps total)." % [card.name, max_r]
			else:
				hint_label.text = "%s: Click an adjacent blue hex to step." % card.name
		&"attack":
			attack_cells = cells
			var tt := card.get_primary_target_type(selected_use_alt)
			var is_aoe := tt != null and tt.area_type != TargetType.AreaType.SINGLE
			if is_aoe:
				hint_label.text = "%s: Aim any hex within Range %d (hover to preview area).%s" % [card.name, max_r, " (Tab to switch)" if card.has_alt_choice() else ""]
			elif attack_cells.is_empty():
				hint_label.text = "%s: No enemies within range %d! Try moving closer%s." % [card.name, max_r, " or press Tab for movement" if card.has_alt_choice() else ""]
			else:
				hint_label.text = "%s: Click a red-highlighted enemy to strike!%s" % [card.name, " (Tab to switch option)" if card.has_alt_choice() else ""]
		_:
			self_cells = cells
			hint_label.text = "%s: Click your hero (gold hex) to cast.%s" % [card.name, " (Tab to switch option)" if card.has_alt_choice() else ""]

	hex_field.set_highlights(move_cells, attack_cells, self_cells)

func _set_hand_collapsed(collapsed: bool) -> void:
	_hand_collapsed = collapsed
	if hand_toggle_btn != null and is_instance_valid(hand_toggle_btn):
		hand_toggle_btn.text = "▲ Show Hand" if collapsed else "▼ Hide Hand"
	if hand == null or not is_instance_valid(hand):
		return
	var target_y := 946.0 if collapsed else _hand_base_y
	var target_a := 0.42 if collapsed else 1.0
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		hand.position.y = target_y
		hand.modulate.a = target_a
		return
	if _hand_tween != null and _hand_tween.is_valid():
		_hand_tween.kill()
	_hand_tween = create_tween()
	_hand_tween.tween_property(hand, "position:y", target_y, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hand_tween.parallel().tween_property(hand, "modulate:a", target_a, 0.18)

func _clear_selection() -> void:
	selected_card_ui = null
	selected_card = null
	selected_use_alt = false
	valid_target_cells.clear()
	_clear_damage_preview()
	if choice_bar != null:
		choice_bar.visible = false
	_hand_manual_open = false
	_set_hand_collapsed(false)
	hand.clear_selection()
	hex_field.clear_highlights()

func _on_hex_clicked(cell: Vector2i) -> void:
	if combat_over:
		return
	if _placement_phase and NetworkManager.is_multiplayer:
		if _is_valid_placement_cell(cell):
			NetworkManager.request_player_placement(cell)
		return
	# Clicking an enemy without an active card/move pins its info panel on the right (even off-turn)
	if selected_card == null and _pending_move_steps <= 0 and _pending_followup_card == null:
		var clicked_u := hex_field.get_unit_at(cell) as Unit if hex_field != null and hex_field.has_cell(cell) else null
		if is_instance_valid(clicked_u) and not clicked_u.is_player and clicked_u.hp > 0:
			if _pinned_inspector_unit == clicked_u:
				_pinned_inspector_unit = null
				_on_hex_hovered(cell)
			else:
				_pinned_inspector_unit = clicked_u
				var obj_at := hex_field.get_tile_object(cell)
				_render_board_inspector(clicked_u, obj_at, true)
			return
		elif _pinned_inspector_unit != null:
			_pinned_inspector_unit = null
			_on_hex_hovered(cell)
			return
	if not is_player_turn:
		return
	# Handle ongoing step-by-step movement (1 tile at a time)
	# Only finish movement early when explicitly clicking the player's own hex (or exhausting all steps)
	if _pending_move_steps > 0:
		if cell == player.board_pos:
			_finish_pending_move()
			hint_label.text = "Movement finished."
			return
		if not valid_target_cells.has(cell):
			_on_hex_hovered(cell)
			hint_label.text = "Move (%d step%s left): Click a blue hex to step, or click your hero to finish moving." % [
				_pending_move_steps,
				"" if _pending_move_steps == 1 else "s",
			]
			return
		if NetworkManager.is_multiplayer:
			if active_actor_peer != multiplayer.get_unique_id() or _move_step_in_flight:
				return
			_move_step_in_flight = true
			NetworkManager.request_move_step(cell)
			return
		_apply_single_move_step(player, cell, true)
		return

	# Handle Phase 2 follow-up targeting after moving (for [Move, Attack] cards like Flame Wave)
	if _pending_followup_card != null:
		var f_kind := _pending_followup_card.get_followup_highlight_kind(_pending_followup_use_alt)
		if cell == player.board_pos and (f_kind == &"attack" or not valid_target_cells.has(cell)):
			var skipped_name := _pending_followup_card.name
			_clear_followup()
			_clear_selection()
			hint_label.text = "%s follow-up skipped." % skipped_name
			return
		if not valid_target_cells.has(cell):
			_on_hex_hovered(cell)
			hint_label.text = "%s: Aim follow-up effect (click a highlighted hex, or click your hero to skip)." % _pending_followup_card.name
			return
		var f_card := _pending_followup_card
		var f_alt := _pending_followup_use_alt
		var f_ctx := _pending_followup_ctx.duplicate()
		f_ctx["followup_phase"] = true
		f_ctx["pact_bonus"] = _pact_next_atk_bonus
		f_ctx["double_next_card"] = double_next_card
		_clear_followup()
		_clear_selection()
		if NetworkManager.is_multiplayer:
			if active_actor_peer != multiplayer.get_unique_id():
				return
			var f_id := f_card.get_effective_id()
			if f_id == ApostateForge.CARD_ID and GameStateNode.apostate_crafted:
				NetworkManager.sync_apostate_card(GameStateNode.apostate_card_name, GameStateNode.apostate_card_specs)
			NetworkManager.request_play_card(f_id, cell, f_alt, f_ctx)
			return
		_execute_card_for_actor(player, f_card, cell, f_alt, true, f_ctx)
		return

	if selected_card == null:
		_on_hex_hovered(cell)
		return
	if not valid_target_cells.has(cell):
		_clear_selection()
		hint_label.text = "Selection cancelled."
		return

	var card := selected_card
	var use_alt := selected_use_alt
	var eff_cost_play := maxi(0, card.cost - next_card_discount)
	if eff_cost_play > energy:
		return

	if NetworkManager.is_multiplayer:
		if active_actor_peer != multiplayer.get_unique_id():
			hint_label.text = "Wait for your turn (%s is acting)." % NetworkManager.get_peer_display_name(active_actor_peer)
			return
		_clear_selection()
		var eff_id := card.get_effective_id()
		if eff_id == ApostateForge.CARD_ID and GameStateNode.apostate_crafted:
			NetworkManager.sync_apostate_card(GameStateNode.apostate_card_name, GameStateNode.apostate_card_specs)
		NetworkManager.request_play_card(eff_id, cell, use_alt, _build_local_actor_ctx())
		return

	_execute_card_for_actor(player, card, cell, use_alt, true, _build_local_actor_ctx())

func _build_local_actor_ctx() -> Dictionary:
	var deck_counts: Dictionary = {}
	for s in Card.SIN_NAMES.keys():
		deck_counts[int(s)] = GameStateNode.count_sin_in_deck(int(s))
	var has_burden := false
	for hc in current_hand:
		if hc != null and hc.get_effective_id() == &"burden":
			has_burden = true
			break
	var rel_list: Array = []
	for r in GameStateNode.relics:
		rel_list.append(String(r))
	return {
		"souls": GameStateNode.souls,
		"dominant_sin": GameStateNode.get_dominant_sin_name(),
		"deck_sin_counts": deck_counts,
		"hand_weight": _get_hand_weight(),
		"burden_in_hand": has_burden,
		"sins_played": sins_played_this_turn,
		"unique_sins": unique_sins_this_turn.size(),
		"last_card_cost": _last_card_cost,
		"last_card_sins": _last_card_sins.duplicate(),
		"pact_bonus": _pact_next_atk_bonus,
		"relics": rel_list,
		"burn_on_hit": int(active_powers.get(AddPowerEffect.PowerType.BURN_ON_HIT, 0)),
		"double_next_card": double_next_card,
	}

func _collect_local_combat_stats() -> Dictionary:
	if not is_instance_valid(player):
		return {}
	return {
		"hp": player.hp,
		"max_hp": player.max_hp,
		"shield": player.shield,
		"temp_hp": player.temp_hp,
		"strength": player.strength,
		"burn": player.burn,
		"thorns": player.thorns,
		"taunt": player.taunt,
		"vulnerable": player.vulnerable,
		"elusive": player.elusive,
		"bonus_range": player.bonus_range,
		"base_turn_weight": player.base_turn_weight,
		"hexes_moved_this_turn": player.hexes_moved_this_turn,
	}

func _execute_card_for_actor(actor: Player, card: Card, cell: Vector2i, use_alt: bool, is_local_actor: bool, actor_ctx: Dictionary = {}) -> void:
	if actor == null or not is_instance_valid(actor) or card == null:
		return
	var is_followup_phase: bool = bool(actor_ctx.get("followup_phase", false))
	var has_followup: bool = (not is_followup_phase) and actor.is_player and card.has_followup_after_move(use_alt)
	var kind_pre := card.get_followup_highlight_kind(use_alt) if is_followup_phase else card.get_highlight_kind_for_mode(use_alt)
	var eff_relics: Array = actor_ctx.get("relics", []) if actor_ctx.has("relics") else []
	var has_gravity := ("gravity_anchor" in eff_relics) if actor_ctx.has("relics") else (is_local_actor and GameStateNode.has_relic(&"gravity_anchor"))
	var has_pact := ("pact_third_sin" in eff_relics) if actor_ctx.has("relics") else (is_local_actor and GameStateNode.has_relic(&"pact_third_sin"))
	if not is_followup_phase and has_gravity and kind_pre == &"move":
		if is_local_actor:
			hint_label.text = "Gravity Anchor prevents Movement actions!"
		return
	var prev_cost: int = int(actor_ctx.get("last_card_cost", _last_card_cost if is_local_actor else -1))
	var prev_sins: Array = actor_ctx.get("last_card_sins", _last_card_sins if is_local_actor else [])
	var cur_pact_bonus: int = int(actor_ctx.get("pact_bonus", _pact_next_atk_bonus if is_local_actor else 0))
	if not is_followup_phase and has_pact and prev_cost >= 0 and not card.sins.is_empty() and card.sins != prev_sins:
		actor.add_shield(2)
		cur_pact_bonus += 2
		if is_local_actor:
			_pact_next_atk_bonus += 2
		actor._spawn_floating_text("+2 SHD / +2 ATK", Color(0.88, 0.46, 0.98))
	var applied_pact := 0
	if cur_pact_bonus > 0 and kind_pre == &"attack":
		applied_pact = cur_pact_bonus
		actor.strength += applied_pact
	var eff_sins_played: int = int(actor_ctx.get("sins_played", sins_played_this_turn if is_local_actor else 0))
	var eff_unique_sins: int = int(actor_ctx.get("unique_sins", unique_sins_this_turn.size() if is_local_actor else 0))
	if hex_field != null:
		hex_field.active_gravity_anchor_override = 1 if has_gravity else 0
	var ok := effect_handler.execute_card(card, actor, cell, hex_field, self, eff_sins_played, use_alt, eff_unique_sins, actor_ctx)
	if hex_field != null:
		hex_field.active_gravity_anchor_override = -1
	if applied_pact > 0:
		actor.strength -= applied_pact
		if ok and is_local_actor:
			_pact_next_atk_bonus = 0
	if not ok:
		return
	var is_mod_card := false
	for eff in card.get_effects_for_mode(use_alt):
		if eff is NextCardModifierEffect:
			is_mod_card = true
			break
	var paid_cost := card.cost
	if not is_followup_phase and is_local_actor and not is_mod_card and next_card_discount > 0:
		paid_cost = maxi(0, card.cost - next_card_discount)
		next_card_discount = 0
	var should_echo := (not has_followup) and bool(actor_ctx.get("double_next_card", double_next_card if is_local_actor else false))
	if not is_mod_card and should_echo:
		if is_local_actor:
			double_next_card = false
		actor._spawn_floating_text("ECHO CAST!", Color(0.84, 0.56, 1.0))
		if hex_field != null:
			hex_field.active_gravity_anchor_override = 1 if has_gravity else 0
		effect_handler.execute_card(card, actor, cell, hex_field, self, eff_sins_played, use_alt, eff_unique_sins, actor_ctx)
		if hex_field != null:
			hex_field.active_gravity_anchor_override = -1

	# Trigger hazard / interactable if player moved onto a tile object
	if not is_followup_phase and card.get_highlight_kind_for_mode(use_alt) == &"move":
		actor.hexes_moved_this_turn += 1
		hex_field._apply_hazard_on_entry(actor, cell)
		if is_local_actor and hex_field.get_tile_object(cell) == HexField.TileObject.GOLD_BAG and not combat_over:
			hex_field.tile_objects.erase(cell)
			hex_field.queue_redraw()
			_clear_followup()
			_finish_pending_move()
			_trigger_victory_sequence()
			return
		if hex_field.get_tile_object(cell) == HexField.TileObject.CURSED_MIRE:
			card.weight += 2
			if is_local_actor:
				hint_label.text = "Cursed Mire! +2 Weight added."

	# Audio + procedural VFX feedback (boosted for Rare, Forbidden, and Power cards!)
	var actor_label := "You" if is_local_actor else actor.unit_name.split(" ")[0]
	var actor_col := Color(1.0, 0.84, 0.35) if is_local_actor else Color(0.48, 0.88, 1.0)
	if not is_followup_phase:
		_record_played_card_history(actor_label, actor_col, card, use_alt, not is_local_actor)
		if not is_local_actor:
			hint_label.text = "%s played %s!" % [actor_label, card.name]
			_animate_played_card_banner(actor_label, actor_col, card, false)

	var fx_pos := hex_field.map_to_global_center(cell)
	if vfx != null:
		vfx.play_card_fx(card, fx_pos, false, actor.position if is_instance_valid(actor) else Vector2.INF)
	var is_big_card := card.rarity == "Forbidden" or card.rarity == "Rare" or ("Power" in card.tags)
	var kind := kind_pre
	if sfx != null:
		_play_card_sfx(card, use_alt, kind, is_big_card)
	# Occasional non-mechanical flavor bark from a living enemy reacting to the card
	if not is_followup_phase and not enemies.is_empty():
		var living_e: Array[Unit] = []
		for e in enemies:
			if is_instance_valid(e) and e.hp > 0:
				living_e.append(e)
		if not living_e.is_empty():
			var speaker: Unit = living_e[randi() % living_e.size()]
			var bark := EnemyBarkLibrary.pick_card_reaction(speaker, card)
			if bark != "":
				speaker.show_bark(bark)
	if kind == &"attack" and is_instance_valid(actor):
		actor.face_world_pos(fx_pos)
		actor.play_anim("attack")
	if kind == &"attack" and is_big_card:
		_trigger_screen_shake(7.5 if card.rarity == "Forbidden" else 4.5)
	elif not is_followup_phase and "Power" in card.tags:
		_trigger_screen_shake(3.5)

	# Power: BURN_ON_HIT
	var burn_on_hit: int = int(actor_ctx.get("burn_on_hit", active_powers.get(AddPowerEffect.PowerType.BURN_ON_HIT, 0) if is_local_actor else 0))
	if burn_on_hit > 0 and kind == &"attack":
		var hit_u := hex_field.get_unit_at(cell) as Unit
		if is_instance_valid(hit_u) and not hit_u.is_player and hit_u.hp > 0:
			hit_u.add_burn(burn_on_hit)

	if is_local_actor and not is_followup_phase:
		GameStateNode.record_stat("cards_played", 1)
		_last_card_cost = card.cost
		_last_card_sins = card.sins.duplicate()
		energy = maxi(0, energy - paid_cost)
		if card.sins.size() > 0:
			sins_played_this_turn += 1
			for s in card.sins:
				if not (s in unique_sins_this_turn):
					unique_sins_this_turn.append(s)
			# Power: STRENGTH_ON_SIN_VARIETY
			var var_str: int = active_powers.get(AddPowerEffect.PowerType.STRENGTH_ON_SIN_VARIETY, 0)
			if var_str > 0 and not _sin_variety_triggered_this_turn and unique_sins_this_turn.size() >= 3:
				_sin_variety_triggered_this_turn = true
				actor.strength += var_str
				actor.queue_redraw()
			GameStateNode.record_sin_played(card)

		var idx := current_hand.find(card)
		if idx >= 0:
			current_hand.remove_at(idx)
			if not card.exhaust:
				discard_pile.append(card)
			else:
				hint_label.text = "%s was exhausted (destroyed)." % card.name
				_trigger_enemies_on_exhaust()

		_clear_selection()
		hand.cost_discount = next_card_discount
		hand.display_hand(current_hand, energy)
		# If this was a multi-step Move(x) card (or an attack/self card with bonus MoveSteps), let the player dance step-by-step
		if kind == &"move":
			if has_followup:
				_pending_followup_card = card
				_pending_followup_use_alt = use_alt
				_pending_followup_ctx = _build_local_actor_ctx()
			var total_steps := card.get_max_range_for_mode(use_alt)
			if total_steps > 1 and _get_adjacent_walkable_cells(actor.board_pos).size() > 0:
				_pending_move_steps = total_steps - 1
				_pending_move_card = card
				_pending_move_use_alt = use_alt
				_show_step_move_highlights()
			elif has_followup:
				_begin_followup_targeting()
		else:
			var bonus_steps := 0
			var eff_list: Array = card.alt_effects if use_alt else card.effects
			for eff in eff_list:
				if eff is MoveSteps:
					bonus_steps += (eff as MoveSteps).max_steps
			if bonus_steps > 0 and _get_adjacent_walkable_cells(actor.board_pos).size() > 0:
				_pending_move_steps = bonus_steps
				_pending_move_card = card
				_pending_move_use_alt = use_alt
				_show_step_move_highlights()
	_refresh_hud()
	if not is_followup_phase:
		EventBus.card_played.emit(card, cell)
	if NetworkManager.is_multiplayer and NetworkManager.is_host and not combat_over:
		call_deferred("_broadcast_full_state", true)

func _apply_single_move_step(actor: Player, cell: Vector2i, is_local_actor: bool) -> void:
	if is_local_actor:
		_move_step_in_flight = false
	if actor == null or not is_instance_valid(actor) or actor.hp <= 0:
		if is_local_actor and _pending_move_steps > 0:
			_finish_pending_move()
		return
	if actor.board_pos == cell:
		# Already reconciled to this hex by a silent snapshot — still consume the pending step cleanly
		if is_local_actor and _pending_move_steps > 0:
			_pending_move_steps -= 1
			if _pending_move_steps <= 0 or _get_adjacent_walkable_cells(actor.board_pos).is_empty():
				_finish_pending_move()
			else:
				_show_step_move_highlights()
		return
	if not hex_field.has_cell(cell) or hex_field.is_cell_occupied(cell) or hex_field.is_blocking_object(cell):
		return
	if hex_field.hex_distance(actor.board_pos, cell) != 1:
		return
	actor.move_to_cell(cell)
	actor.hexes_moved_this_turn += 1
	hex_field._apply_hazard_on_entry(actor, cell)
	if is_local_actor and hex_field.get_tile_object(cell) == HexField.TileObject.GOLD_BAG and not combat_over:
		hex_field.tile_objects.erase(cell)
		hex_field.queue_redraw()
		_finish_pending_move()
		if sfx != null:
			sfx.play("coin")
		_trigger_victory_sequence()
		return
	if is_local_actor and hex_field.get_tile_object(cell) == HexField.TileObject.CURSED_MIRE and _pending_move_card != null:
		_pending_move_card.weight += 2
		hint_label.text = "Cursed Mire! +2 Weight added."
	if sfx != null:
		sfx.play("move")
	if is_local_actor:
		_pending_move_steps -= 1
		if _pending_move_steps <= 0 or _get_adjacent_walkable_cells(actor.board_pos).is_empty():
			_finish_pending_move()
		else:
			_show_step_move_highlights()
	_refresh_hud()

func _on_remote_move_step(actor_peer: int, target_cell: Vector2i) -> void:
	if combat_over or actor_peer != active_actor_peer:
		return
	var actor: Player = coop_players.get(actor_peer, null)
	if actor == null:
		return
	_apply_single_move_step(actor, target_cell, actor_peer == multiplayer.get_unique_id())
	if NetworkManager.is_multiplayer and NetworkManager.is_host and not combat_over:
		call_deferred("_broadcast_full_state", true)

func _on_coop_hazards_synced(hazards_data: Array) -> void:
	hex_field.tile_objects.clear()
	for entry in hazards_data:
		if entry is Array and entry.size() >= 2:
			hex_field.tile_objects[entry[0]] = int(entry[1])
	hex_field.sync_hazard_fx()
	hex_field.queue_redraw()

func _advance_arena_crumble() -> void:
	_last_crumble_turn = turn_number
	if hex_field == null:
		return
	if NetworkManager.is_multiplayer and not NetworkManager.is_host:
		return
	var collapsed := hex_field.collapse_cracking_cells()
	var next_c := hex_field.pick_next_cracking_cell(14)
	if next_c.x != 999:
		hex_field.add_cracking_cell(next_c)
	if not collapsed.is_empty():
		_trigger_screen_shake(6.0)
	if NetworkManager.is_multiplayer and NetworkManager.is_host:
		NetworkManager.sync_crumble(collapsed, next_c)

func _on_coop_crumble_synced(collapsed_cells: Array, next_cracking: Vector2i) -> void:
	if hex_field == null:
		return
	var collapsed := hex_field.collapse_cracking_cells(collapsed_cells)
	if next_cracking.x != 999:
		hex_field.add_cracking_cell(next_cracking)
	if not collapsed.is_empty():
		_trigger_screen_shake(6.0)

func _on_remote_card_play(actor_peer: int, card_id: StringName, target_cell: Vector2i, use_alt: bool, actor_ctx: Dictionary = {}) -> void:
	if combat_over or actor_peer != active_actor_peer:
		return
	var actor: Player = coop_players.get(actor_peer, null)
	if actor == null or not is_instance_valid(actor) or actor.hp <= 0:
		return
	var is_local := (actor_peer == multiplayer.get_unique_id())
	var card: Card = null
	if is_local:
		for c in current_hand:
			if c != null and c.get_effective_id() == card_id:
				card = c
				break
	if card == null and card_id == ApostateForge.CARD_ID:
		var ap_info: Dictionary = NetworkManager.peer_apostate_cards.get(actor_peer, {})
		var raw_specs: Array = ap_info.get("specs", [])
		if raw_specs.size() > 0:
			var typed_specs: Array[Dictionary] = []
			for s in raw_specs:
				if s is Dictionary:
					typed_specs.append(s)
			card = ApostateForge.build_card(typed_specs, str(ap_info.get("name", "Apocrypha")))
	if card == null:
		card = CardLibrary.get_card_by_id(card_id)
	if card == null:
		return
	_execute_card_for_actor(actor, card, target_cell, use_alt, is_local, actor_ctx)

func _on_remote_end_turn(actor_peer: int, new_turn_order_value: int = -1) -> void:
	if combat_over or actor_peer != active_actor_peer:
		return
	var actor: Player = coop_players.get(actor_peer, null)
	var is_local := (actor_peer == multiplayer.get_unique_id())
	if is_instance_valid(actor):
		_turn_seq_counter += 1
		actor.last_turn_seq = _turn_seq_counter
		if new_turn_order_value >= 0:
			actor.turn_order_value = new_turn_order_value
		else:
			actor.turn_order_value += actor.base_turn_weight + (_get_hand_weight() if is_local else 5)
	if is_local:
		is_player_turn = false
		end_turn_btn.disabled = true
	_refresh_hud()
	EventBus.turn_changed.emit(false, turn_number)
	# Only the host drives turn-order transitions and broadcasts the authoritative next player peer.
	if NetworkManager.is_host:
		await _advance_turn_order()

func _send_initial_hand_weight() -> void:
	if not NetworkManager.is_multiplayer or combat_over:
		return
	NetworkManager.sync_local_player_hp(GameStateNode.current_hp, GameStateNode.max_hp, GameStateNode.bonus_strength)
	if is_instance_valid(player):
		NetworkManager.sync_local_player_combat_stats(_collect_local_combat_stats())
	NetworkManager.report_initial_hand_weight(_get_hand_weight())

func _on_coop_player_combat_stats_synced(peer_id: int, stats: Dictionary) -> void:
	var cp: Player = coop_players.get(peer_id, null)
	if not is_instance_valid(cp):
		return
	if peer_id == multiplayer.get_unique_id():
		return
	cp.max_hp = maxi(1, int(stats.get("max_hp", cp.max_hp)))
	cp.hp = clampi(int(stats.get("hp", cp.hp)), 0, cp.max_hp)
	cp.shield = int(stats.get("shield", cp.shield))
	cp.temp_hp = int(stats.get("temp_hp", cp.temp_hp))
	cp.strength = int(stats.get("strength", cp.strength))
	cp.burn = int(stats.get("burn", cp.burn))
	cp.thorns = int(stats.get("thorns", cp.thorns))
	cp.taunt = int(stats.get("taunt", cp.taunt))
	cp.vulnerable = int(stats.get("vulnerable", cp.vulnerable))
	cp.elusive = int(stats.get("elusive", cp.elusive))
	cp.bonus_range = int(stats.get("bonus_range", cp.bonus_range))
	cp.base_turn_weight = int(stats.get("base_turn_weight", cp.base_turn_weight))
	cp.hexes_moved_this_turn = int(stats.get("hexes_moved_this_turn", cp.hexes_moved_this_turn))
	cp.queue_redraw()
	_refresh_hud()

func _on_coop_victory_synced() -> void:
	if not combat_over:
		_trigger_victory_sequence()

func _on_coop_player_hp_synced(peer_id: int, cur_hp: int, max_hp_val: int, bonus_str: int) -> void:
	var cp: Player = coop_players.get(peer_id, null)
	if not is_instance_valid(cp):
		return
	cp.max_hp = maxi(1, max_hp_val)
	cp.hp = clampi(cur_hp, 0, cp.max_hp)
	cp.strength = bonus_str
	cp.queue_redraw()
	_refresh_hud()

func _on_coop_initial_hand_weight_synced(peer_id: int, weight: int) -> void:
	if combat_over or _initial_weights_applied.has(peer_id):
		return
	_initial_weights_applied[peer_id] = true
	var cp: Player = coop_players.get(peer_id, null)
	if is_instance_valid(cp):
		cp.turn_order_value += maxi(0, weight)
	_refresh_hud()
	if NetworkManager.is_host and not _placement_phase and _waiting_for_initial_weights and _initial_weights_applied.size() >= coop_players.size():
		_waiting_for_initial_weights = false
		await _advance_turn_order()

func _is_valid_placement_cell(cell: Vector2i) -> bool:
	if hex_field == null or not hex_field.has_cell(cell) or cell.x >= 0:
		return false
	if hex_field.is_blocking_object(cell):
		return false
	var obj := hex_field.get_tile_object(cell)
	if obj == HexField.TileObject.ABYSS_PIT or obj == HexField.TileObject.BOMB_KEG:
		return false
	var occ := hex_field.get_unit_at(cell)
	return occ == null or occ == player

func _refresh_placement_highlights() -> void:
	if not _placement_phase or hex_field == null:
		return
	var cells: Array[Vector2i] = []
	for c in hex_field.cells.keys():
		if c is Vector2i and _is_valid_placement_cell(c):
			cells.append(c)
	hex_field.set_highlights(cells, [], [])

func _on_coop_player_placed(peer_id: int, cell: Vector2i) -> void:
	if not _placement_phase or combat_over:
		return
	var cp: Player = coop_players.get(peer_id, null)
	if not is_instance_valid(cp) or hex_field == null:
		return
	if not hex_field.has_cell(cell) or cell.x >= 0 or hex_field.is_blocking_object(cell):
		return
	var occ := hex_field.get_unit_at(cell)
	if occ != null and occ != cp:
		return
	cp.move_to_cell(cell)
	_refresh_placement_highlights()

func _on_coop_placement_done() -> void:
	if not _placement_phase:
		return
	_placement_phase = false
	hex_field.clear_highlights()
	end_turn_btn.text = "End Turn"
	end_turn_btn.disabled = true
	if NetworkManager.is_host:
		if _initial_weights_applied.size() >= coop_players.size():
			_waiting_for_initial_weights = false
			_broadcast_full_state(true)
			await _advance_turn_order()
		else:
			hint_label.text = "Calculating initial turn order from starting hands..."
	else:
		hint_label.text = "Combat begins!"
	_refresh_hud()

func _on_coop_active_peer_synced(next_peer_id: int) -> void:
	if combat_over:
		return
	_pending_move_steps = 0
	_pending_move_card = null
	_pending_move_use_alt = false
	_move_step_in_flight = false
	_clear_followup()
	_waiting_for_initial_weights = false
	double_next_card = false
	next_card_discount = 0
	active_actor_peer = next_peer_id
	if active_actor_peer == multiplayer.get_unique_id():
		turn_number += 1
		_start_player_turn(false)
	else:
		is_player_turn = false
		_set_active_turn_unit(coop_players.get(active_actor_peer, null))
		end_turn_btn.disabled = true
		hint_label.text = "Waiting for %s's turn..." % NetworkManager.get_peer_display_name(active_actor_peer)
		_refresh_hud()

func _broadcast_full_state(silent: bool = false) -> void:
	if not NetworkManager.is_multiplayer or not NetworkManager.is_host:
		return
	var players_arr: Array = []
	for pid in coop_players.keys():
		var p: Player = coop_players[pid]
		if not is_instance_valid(p):
			continue
		players_arr.append({
			"peer_id": int(pid),
			"pos": p.board_pos,
			"hp": p.hp, "max_hp": p.max_hp,
			"shield": p.shield, "temp_hp": p.temp_hp,
			"strength": p.strength, "burn": p.burn,
			"thorns": p.thorns, "taunt": p.taunt,
			"vulnerable": p.vulnerable, "elusive": p.elusive,
			"bonus_range": p.bonus_range,
			"turn_order_value": p.turn_order_value,
			"last_turn_seq": p.last_turn_seq,
		})
	var enemies_arr: Array = []
	for i in range(enemies.size()):
		var e: Unit = enemies[i]
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var h_ids: Array = []
		for c in e.enemy_hand:
			if c != null:
				h_ids.append(c.get_effective_id())
		var fp_arr: Array = []
		for fo in e.footprint_offsets:
			fp_arr.append(fo)
		enemies_arr.append({
			"name": e.unit_name,
			"pos": e.board_pos,
			"hp": e.hp, "max_hp": e.max_hp,
			"shield": e.shield, "temp_hp": e.temp_hp,
			"strength": e.strength, "burn": e.burn,
			"thorns": e.thorns, "vulnerable": e.vulnerable,
			"elusive": e.elusive, "bonus_range": e.bonus_range,
			"attack_damage": e.attack_damage, "attack_range": e.attack_range,
			"enemy_tier": e.enemy_tier, "ai_targeting": e.ai_targeting,
			"ai_pathing": e.ai_pathing, "base_turn_weight": e.base_turn_weight,
			"sin_color": e.sin_color, "footprint": fp_arr,
			"turn_order_value": e.turn_order_value,
			"last_turn_seq": e.last_turn_seq,
			"hand_ids": h_ids,
		})
	var h_arr: Array = []
	for cell_k in hex_field.tile_objects.keys():
		h_arr.append([cell_k, int(hex_field.tile_objects[cell_k])])
	var t_arr: Array = []
	for cell_k in hex_field.telegraphed_cells.keys():
		t_arr.append([cell_k, int(hex_field.telegraphed_cells[cell_k])])
	var cells_arr: Array = []
	for cell_k in hex_field.cells.keys():
		cells_arr.append(cell_k)
	var crack_arr: Array = []
	for cell_k in hex_field.cracking_cells.keys():
		crack_arr.append(cell_k)

	NetworkManager.sync_full_state({
		"scene": "game",
		"silent": silent,
		"act": GameStateNode.current_act,
		"node_id": GameStateNode.active_node_name,
		"node_type": "combat",
		"is_elite": NetworkManager.active_node_is_elite,
		"is_finale": (level != null and level.is_boss),
		"node_seed": NetworkManager.active_coop_seed,
		"placement_phase": _placement_phase,
		"active_actor_peer": active_actor_peer,
		"turn_number": turn_number,
		"turn_seq_counter": _turn_seq_counter,
		"combat_over": combat_over,
		"players": players_arr,
		"enemies": enemies_arr,
		"hazards": h_arr,
		"telegraphs": t_arr,
		"cells": cells_arr,
		"cracking": crack_arr,
	})
	if not silent:
		hint_label.text = "Full state pushed to all partners."

func _on_coop_full_state_synced(snapshot: Dictionary) -> void:
	if NetworkManager.is_host:
		return
	var is_silent := bool(snapshot.get("silent", false))
	var was_placement := _placement_phase
	var synced_placement := bool(snapshot.get("placement_phase", false))
	_placement_phase = synced_placement
	_waiting_for_initial_weights = false

	# Reconcile crumbled/missing cells if provided
	var synced_cells: Array = snapshot.get("cells", [])
	if not synced_cells.is_empty():
		var keep_map: Dictionary = {}
		for sc in synced_cells:
			keep_map[sc] = true
		for existing_c in hex_field.cells.keys().duplicate():
			if not keep_map.has(existing_c):
				hex_field.cells.erase(existing_c)
	hex_field.cracking_cells.clear()
	for cc in snapshot.get("cracking", []):
		hex_field.cracking_cells[cc] = true

	hex_field.occupants.clear()
	turn_number = int(snapshot.get("turn_number", turn_number))
	_turn_seq_counter = int(snapshot.get("turn_seq_counter", _turn_seq_counter))
	var was_combat_over := combat_over
	var synced_combat_over := bool(snapshot.get("combat_over", false))
	combat_over = synced_combat_over
	active_actor_peer = int(snapshot.get("active_actor_peer", active_actor_peer))

	for pd in snapshot.get("players", []):
		var pid: int = int(pd.get("peer_id", -1))
		var p: Player = coop_players.get(pid, null)
		if is_instance_valid(p):
			var prev_pos: Vector2i = p.board_pos
			var new_pos: Vector2i = pd.get("pos", p.board_pos)
			p.board_pos = new_pos
			p.hp = int(pd.get("hp", p.hp))
			p.max_hp = int(pd.get("max_hp", p.max_hp))
			p.shield = int(pd.get("shield", p.shield))
			p.temp_hp = int(pd.get("temp_hp", p.temp_hp))
			p.strength = int(pd.get("strength", p.strength))
			p.burn = int(pd.get("burn", p.burn))
			p.thorns = int(pd.get("thorns", p.thorns))
			p.taunt = int(pd.get("taunt", p.taunt))
			p.vulnerable = int(pd.get("vulnerable", p.vulnerable))
			p.elusive = int(pd.get("elusive", p.elusive))
			p.bonus_range = int(pd.get("bonus_range", p.bonus_range))
			p.turn_order_value = int(pd.get("turn_order_value", p.turn_order_value))
			p.last_turn_seq = int(pd.get("last_turn_seq", p.last_turn_seq))
			var p_tweening: bool = (p._tween != null and p._tween.is_valid())
			if is_silent and p_tweening and prev_pos == new_pos:
				# Already smoothly tweening to this exact hex — let walk animation finish cleanly
				pass
			elif is_silent and prev_pos != new_pos and p.hp > 0:
				p.move_to_cell(new_pos)
			else:
				if p_tweening:
					p._tween.kill()
				p.position = hex_field.map_to_global_center(p.board_pos)
				if p.hp > 0:
					p.play_anim("idle")
			if p.hp > 0:
				hex_field.register_unit(p, p.board_pos)
			p.queue_redraw()

	var synced_enemies: Array = snapshot.get("enemies", [])
	for i in range(enemies.size() - 1, -1, -1):
		var e: Unit = enemies[i]
		if i >= synced_enemies.size():
			enemies.remove_at(i)
			if is_instance_valid(e):
				e.queue_free()
	# Spawn any enemies that exist on Host (e.g. summoned or previously desync-killed on client)
	if enemies.size() < synced_enemies.size():
		var unit_scene: PackedScene = load("res://main_game/game_elements/Unit.tscn")
		while enemies.size() < synced_enemies.size():
			var new_e := unit_scene.instantiate() as Unit
			new_e.is_player = false
			new_e.board = hex_field
			units_container.add_child(new_e)
			new_e.died.connect(_on_unit_died)
			enemies.append(new_e)
	for i in range(synced_enemies.size()):
		var ed: Dictionary = synced_enemies[i]
		var e: Unit = enemies[i]
		if is_instance_valid(e):
			var prev_e_pos: Vector2i = e.board_pos
			var new_e_pos: Vector2i = ed.get("pos", e.board_pos)
			e.unit_name = str(ed.get("name", e.unit_name))
			e.board = hex_field
			e.board_pos = new_e_pos
			e.hp = int(ed.get("hp", e.hp))
			e.max_hp = int(ed.get("max_hp", e.max_hp))
			e.shield = int(ed.get("shield", e.shield))
			e.temp_hp = int(ed.get("temp_hp", e.temp_hp))
			e.strength = int(ed.get("strength", e.strength))
			e.burn = int(ed.get("burn", e.burn))
			e.thorns = int(ed.get("thorns", e.thorns))
			e.vulnerable = int(ed.get("vulnerable", e.vulnerable))
			e.elusive = int(ed.get("elusive", e.elusive))
			e.bonus_range = int(ed.get("bonus_range", e.bonus_range))
			e.attack_damage = int(ed.get("attack_damage", e.attack_damage))
			e.attack_range = int(ed.get("attack_range", e.attack_range))
			e.enemy_tier = int(ed.get("enemy_tier", e.enemy_tier))
			e.ai_targeting = int(ed.get("ai_targeting", e.ai_targeting))
			e.ai_pathing = int(ed.get("ai_pathing", e.ai_pathing))
			e.base_turn_weight = int(ed.get("base_turn_weight", e.base_turn_weight))
			if ed.has("sin_color"):
				e.sin_color = ed["sin_color"]
			if ed.has("footprint") and ed["footprint"] is Array and ed["footprint"].size() > 0:
				var fp_typed: Array[Vector2i] = []
				for fo in ed["footprint"]:
					fp_typed.append(fo)
				e.footprint_offsets = fp_typed
			e.turn_order_value = int(ed.get("turn_order_value", e.turn_order_value))
			e.last_turn_seq = int(ed.get("last_turn_seq", e.last_turn_seq))
			var e_tweening: bool = (e._tween != null and e._tween.is_valid())
			if is_silent and e_tweening and prev_e_pos == new_e_pos:
				# Already smoothly tweening to this exact hex — let walk animation finish cleanly
				pass
			elif is_silent and prev_e_pos != new_e_pos and e.hp > 0:
				e.move_to_cell(new_e_pos)
			else:
				if e_tweening:
					e._tween.kill()
				e.position = e.get_visual_position(hex_field, e.board_pos)
				if e.hp > 0:
					e.play_anim("idle")
			if e.hp > 0:
				hex_field.register_unit(e, e.board_pos)
			var synced_hand: Array[Card] = []
			for cid in ed.get("hand_ids", []):
				var card_obj := CardLibrary.get_card_by_id(StringName(cid))
				if card_obj != null:
					synced_hand.append(card_obj)
			if synced_hand.size() > 0:
				e.enemy_hand = synced_hand
			e.queue_redraw()

	hex_field.tile_objects.clear()
	for entry in snapshot.get("hazards", []):
		if entry is Array and entry.size() >= 2:
			hex_field.tile_objects[entry[0]] = int(entry[1])
	hex_field.telegraphed_cells.clear()
	for entry in snapshot.get("telegraphs", []):
		if entry is Array and entry.size() >= 2:
			hex_field.telegraphed_cells[entry[0]] = int(entry[1])
	hex_field.sync_hazard_fx()
	hex_field.queue_redraw()

	if _placement_phase:
		is_player_turn = false
		end_turn_btn.text = "Waiting..."
		end_turn_btn.disabled = true
		_refresh_placement_highlights()
	else:
		if was_placement:
			hex_field.clear_highlights()
		end_turn_btn.text = "End Turn"
		is_player_turn = (not combat_over and active_actor_peer == multiplayer.get_unique_id())
		end_turn_btn.disabled = not is_player_turn
		_set_active_turn_unit(coop_players.get(active_actor_peer, null))
		if is_player_turn and (was_placement or (not is_silent and energy <= 0 and current_hand.size() > 0)):
			energy = max_energy
			hand.display_hand(current_hand, energy, false)
	if not is_silent:
		if is_player_turn:
			hint_label.text = "State synced from host! Your turn."
		elif not combat_over and not _placement_phase:
			hint_label.text = "State synced — waiting for %s's turn..." % NetworkManager.get_peer_display_name(active_actor_peer)
		else:
			hint_label.text = "State synced from host!"
	if synced_combat_over and synced_enemies.is_empty() and not was_combat_over:
		combat_over = false
		_trigger_victory_sequence()
		return
	_refresh_hud()

func _open_map_peek_overlay() -> void:
	var ls_scene := load("res://meta_game/level_select/LevelSelect.tscn") as PackedScene
	if ls_scene == null:
		return
	var modal := CanvasLayer.new()
	modal.layer = 25
	add_child(modal)
	var ls := ls_scene.instantiate()
	ls.set("peek_only", true)
	ls.connect("peek_closed", func():
		if is_instance_valid(modal):
			modal.queue_free()
	)
	modal.add_child(ls)

func _open_deck_peek_overlay() -> void:
	var vb := _create_overlay()
	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "RUN DECK (%d cards)  •  Dominant Sin: %s" % [GameStateNode.deck.size(), GameStateNode.get_dominant_sin_name()]
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(960, 480)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	for c in GameStateNode.deck:
		if c == null:
			continue
		var ui := CardUI.new()
		ui.setup(c, true)
		grid.add_child(ui)

	var close_btn := Button.new()
	close_btn.theme_type_variation = &"AccentButton"
	close_btn.text = "Return to Combat"
	close_btn.custom_minimum_size = Vector2(240, 52)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func():
		if overlay_layer != null and is_instance_valid(overlay_layer):
			overlay_layer.queue_free()
			overlay_layer = null
			overlay_panel = null
	)
	vb.add_child(close_btn)

func _set_active_turn_unit(unit: Unit) -> void:
	if _active_turn_unit != null and is_instance_valid(_active_turn_unit):
		_active_turn_unit.is_active_turn = false
		_active_turn_unit.queue_redraw()
	_active_turn_unit = unit
	if unit != null and is_instance_valid(unit) and unit.hp > 0:
		unit.is_active_turn = true
		unit.queue_redraw()
		if hex_field != null:
			hex_field.set_active_turn_cells(unit.get_footprint_cells())
	elif hex_field != null:
		hex_field.set_active_turn_cells([])

func _on_card_right_clicked(_card_ui: CardUI, card: Card) -> void:
	if card == null or inspect_overlay == null:
		return
	for ch in inspect_card_host.get_children():
		ch.queue_free()

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_card_host.add_child(row)

	var holder := Control.new()
	var large_scale := 1.75
	var base_size := Vector2(192, 278 if card.texture != null else 248)
	holder.custom_minimum_size = base_size * large_scale
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(holder)

	var ui := CardUI.new()
	ui.setup(card, true)
	ui.scale = Vector2(large_scale, large_scale)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(ui)

	var kw_tip := Keywords.build_tooltip(card.get_description())
	if kw_tip != "":
		var kw_panel := PanelContainer.new()
		kw_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kw_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var kst := StyleBoxFlat.new()
		kst.bg_color = Color(0.05, 0.02, 0.07, 1.0)
		kst.border_color = Color(0.92, 0.76, 0.38, 1.0)
		kst.set_border_width_all(2)
		kst.set_corner_radius_all(8)
		kst.content_margin_left = 18
		kst.content_margin_right = 18
		kst.content_margin_top = 14
		kst.content_margin_bottom = 14
		kw_panel.add_theme_stylebox_override("panel", kst)
		row.add_child(kw_panel)

		var kvb := VBoxContainer.new()
		kvb.add_theme_constant_override("separation", 10)
		kvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kw_panel.add_child(kvb)

		var khdr := Label.new()
		khdr.text = "KEYWORDS & EFFECTS"
		khdr.add_theme_font_size_override("font_size", 16)
		khdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44, 1.0))
		khdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kvb.add_child(khdr)

		var klbl := Label.new()
		klbl.text = kw_tip
		klbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		klbl.custom_minimum_size = Vector2(360, 0)
		klbl.add_theme_font_size_override("font_size", 17)
		klbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
		klbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kvb.add_child(klbl)

	var hint := Label.new()
	hint.theme_type_variation = &"MutedLabel"
	hint.text = "Click or press Esc to close"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspect_card_host.add_child(hint)

	inspect_overlay.visible = true

func _close_card_inspect() -> void:
	if inspect_overlay != null:
		inspect_overlay.visible = false

var _tut_layer: CanvasLayer = null
var _tut_step: int = 0
const _TUT_STEPS: Array[Dictionary] = [
	{"title": "1/6 — Your Hand & Energy", "body": "Play cards using Energy (bottom-left ⚡). Click a card to select it, then click a highlighted hex.\nRIGHT-CLICK any card in your hand to open its full detailed view."},
	{"title": "2/6 — Turn Order & Card Weight", "body": "Look at the Turn Order bar at the top-center. Every card has a Weight.\nWhen you end your turn, your drawn hand's total Weight + your class's Base Turn Weight is added to your score.\nLighter hands act faster—even taking two turns in a row!"},
	{"title": "3/6 — Enemy Intents", "body": "The left panel lists every enemy's upcoming hand (1–2 cards).\nHover or click an enemy card badge to preview its exact effects and range."},
	{"title": "4/6 — Units, Statuses & Hazards", "body": "Hover any enemy, your hero, or a hazard hex to open the right-side Inspector.\nIt shows HP, Range, statuses (SHD, STR, BRN, VUL, THN, ELV), and exact tile effects."},
	{"title": "5/6 — Step-by-Step Movement", "body": "Move cards highlight 1 adjacent blue hex at a time so you can step carefully around hazards.\nHover or click enemies mid-move to inspect them without cancelling; click your hero to stop moving early.\nSome cards have a second option (e.g. Step 2)—press Tab to toggle!"},
	{"title": "6/6 — Defeat the Training Imp!", "body": "Close this tip and defeat the Training Imp to complete the tutorial.\n(Tip: Move close and use Strike, or end your turn to watch turn order advance.)"},
]

const _TUT_TURN_ORDER_STEPS: Array[Dictionary] = [
	{"title": "1/3 — Lethal Threat at 4 HP", "body": "You only have 4 HP, and the Training Executioner's next strike (8 dmg at Turn Order 8) will kill you.\nYou can't defeat it in a single turn—so you'll need to earn a second turn before it acts."},
	{"title": "2/3 — Shed Heavy Cards First", "body": "At the end of your turn, you redraw to 5 cards, and your new hand's total Weight (+ Base Weight 4) is added to your Turn Order.\nUnplayed cards stay in your hand—so play your heaviest cards first to clear them out and draw lighter ones!"},
	{"title": "3/3 — Beat Turn Order 8", "body": "Keep your redrawn hand light enough to stay under Turn Order 8, and you'll act again to finish the Executioner before it can swing."},
]

const _TUT_MP_TARGETING_STEPS: Array[Dictionary] = [
	{"title": "1/4 — Reach the Bag of Gold Unscathed", "body": "In co-op, every enemy follows a targeting rule (shown as a colored tag on the Enemy Intents panel—hover any tag for details).\nYou only have Movement cards and 25 HP; every enemy hit is lethal! Reach the golden Bag of Gold on the far right without being targeted."},
	{"title": "2/4 — Know Your Allies", "body": "Three non-controllable allies stand on the field to absorb attacks if you position smartly:\n• Wounded Squire (10 HP) — Lowest HP\n• Iron Paladin (60 HP, 15 Shield) — Highest HP & Most Shield\n• Cursed Martyr (18 HP, 4 Vulnerable) — Most Debuffs"},
	{"title": "3/4 — Read the 6 Targeting Modes", "body": "• NEAREST: hits closest hero.  • STALKER: hits farthest hero in range (step closer than an ally!).\n• HUNTER: hits lowest HP in range.  • RIVAL: hits highest HP in range.\n• ZEALOT: hits most debuffed in range.  • BREAKER: hits most shielded in range.\nIf an enemy's preferred target is out of range, it falls back to whoever IS in range!"},
	{"title": "4/4 — Watch Turn Order & Range", "body": "Enemies act one after another between your turns. Hover an enemy's card in the left panel to preview its Range, then move to a safe hex before ending your turn!"},
]

func _apply_mp_targeting_tutorial_setup() -> void:
	if hex_field == null or not is_instance_valid(player):
		return
	hex_field.unregister_unit(player)
	player.board_pos = Vector2i(-3, 1)
	hex_field.register_unit(player, Vector2i(-3, 1))
	player.position = player.get_visual_position(hex_field, Vector2i(-3, 1))
	player.max_hp = 25
	player.hp = 25
	player.shield = 0
	player.vulnerable = 0
	player.burn = 0
	player.base_turn_weight = 1
	player.turn_order_value = 0
	player.last_turn_seq = -100
	player.queue_redraw()
	max_energy = 1

	# Register player + 3 non-controllable showcase allies in coop_players so CombatEnemyAI runs real co-op targeting
	coop_players.clear()
	coop_players[1] = player
	var ally_specs: Array[Dictionary] = [
		{"id": 2, "name": "Wounded Squire", "char": "Mirror Thief", "pos": Vector2i(-1, 2), "hp": 10, "max_hp": 40, "shield": 0, "vuln": 0},
		{"id": 3, "name": "Iron Paladin", "char": "Iron Sleeper", "pos": Vector2i(0, -1), "hp": 60, "max_hp": 60, "shield": 15, "vuln": 0},
		{"id": 4, "name": "Cursed Martyr", "char": "Cinder Zealot", "pos": Vector2i(2, 1), "hp": 18, "max_hp": 40, "shield": 0, "vuln": 4},
	]
	var p_scene: PackedScene = load("res://main_game/game_elements/Player.tscn")
	for spec in ally_specs:
		var ally := p_scene.instantiate() as Player
		ally.board = hex_field
		ally.board_pos = spec["pos"]
		ally.configure_for_class(spec["name"], spec["char"], false)
		ally.max_hp = int(spec["max_hp"])
		ally.hp = int(spec["hp"])
		ally.shield = int(spec["shield"])
		ally.vulnerable = int(spec["vuln"])
		ally.turn_order_value = 9999
		units_container.add_child(ally)
		hex_field.register_unit(ally, ally.board_pos)
		ally.position = ally.get_visual_position(hex_field, ally.board_pos)
		ally.queue_redraw()
		coop_players[int(spec["id"])] = ally

	# Stagger the 6 enemies' Turn Orders so they alternate cleanly after the player's turns (0, 6, 12, 18, 24)
	var enemy_tos: Array[int] = [3, 9, 15, 21, 22, 23]
	for i in range(enemies.size()):
		if is_instance_valid(enemies[i]):
			enemies[i].turn_order_value = enemy_tos[i] if i < enemy_tos.size() else (25 + i)
			enemies[i].last_turn_seq = -50 + i

	# Place the golden goal tile on the far right
	hex_field.tile_objects.clear()
	hex_field.tile_objects[Vector2i(3, 0)] = HexField.TileObject.GOLD_BAG
	hex_field.sync_hazard_fx()
	hex_field.queue_redraw()

	# Movement-only Weight-1 deck so player Turn Order reliably advances by +6 (1 base + 5 hand weight)
	current_hand.clear()
	discard_pile.clear()
	draw_pile.clear()
	for _i in range(5):
		current_hand.append(CardLibrary.make_card("Nimble Stride", 1, [Card.Sin.LUST], [Fx.move(2)], "Move up to 2 hexes.", "Common", &"tut_nimble_stride", 1))
	for _i in range(10):
		draw_pile.append(CardLibrary.make_card("Nimble Stride", 1, [Card.Sin.LUST], [Fx.move(2)], "Move up to 2 hexes.", "Common", &"tut_nimble_stride", 1))

func _apply_turn_order_tutorial_setup() -> void:
	if is_instance_valid(player) and hex_field != null:
		player.board_pos = Vector2i(-1, 0)
		hex_field.register_unit(player, Vector2i(-1, 0))
		player.position = player.get_visual_position(hex_field, Vector2i(-1, 0))
		player.max_hp = 30
		player.hp = 4
		player.base_turn_weight = 4
		player.turn_order_value = 0
		player.last_turn_seq = -100
		player.queue_redraw()
	if enemies.size() > 0 and is_instance_valid(enemies[0]):
		enemies[0].turn_order_value = 8
		enemies[0].last_turn_seq = -50
	current_hand.clear()
	discard_pile.clear()
	draw_pile.clear()
	current_hand.append(CardLibrary.make_card("Leaden Smash", 1, [Card.Sin.WRATH], [Fx.damage(7, 1)], "Crushing blow, heavy to carry.", "Common", &"tut_leaden_smash", 4))
	current_hand.append(CardLibrary.make_card("Iron Cleave", 1, [Card.Sin.WRATH], [Fx.damage(7, 1)], "Heavy iron arc.", "Common", &"tut_iron_cleave", 4))
	current_hand.append(CardLibrary.make_card("Quick Jab", 1, [Card.Sin.WRATH], [Fx.damage(5, 1)], "Light, nimble strike.", "Common", &"tut_quick_jab", 1))
	current_hand.append(CardLibrary.make_card("Quick Jab", 1, [Card.Sin.WRATH], [Fx.damage(5, 1)], "Light, nimble strike.", "Common", &"tut_quick_jab", 1))
	current_hand.append(CardLibrary.create_walk())
	for _i in range(5):
		draw_pile.append(CardLibrary.make_card("Feather Slash", 1, [Card.Sin.LUST], [Fx.damage(6, 1)], "Weightless finishing cut.", "Common", &"tut_feather_slash", 0))

func _show_tutorial_coach() -> void:
	if _tut_layer != null and is_instance_valid(_tut_layer):
		_tut_layer.queue_free()
	_tut_layer = CanvasLayer.new()
	_tut_layer.layer = 18
	add_child(_tut_layer)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.position = Vector2(560, 148)
	panel.custom_minimum_size = Vector2(860, 180)
	_tut_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.add_theme_font_size_override("font_size", 24)
	hdr.modulate = Color(1.0, 0.88, 0.42)
	vb.add_child(hdr)

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 18)
	vb.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 12)
	vb.add_child(btn_row)

	var prev_btn := Button.new()
	prev_btn.theme_type_variation = &"SecondaryButton"
	prev_btn.text = "Prev"
	btn_row.add_child(prev_btn)

	var next_btn := Button.new()
	next_btn.theme_type_variation = &"AccentButton"
	next_btn.text = "Next"
	btn_row.add_child(next_btn)

	var skip_btn := Button.new()
	skip_btn.theme_type_variation = &"SecondaryButton"
	skip_btn.text = "Close"
	btn_row.add_child(skip_btn)

	var tut_steps: Array[Dictionary] = _TUT_TURN_ORDER_STEPS if GameStateNode.tutorial_kind == "turn_order" else (_TUT_MP_TARGETING_STEPS if GameStateNode.tutorial_kind == "mp_targeting" else _TUT_STEPS)

	var render := func():
		var st: Dictionary = tut_steps[_tut_step]
		hdr.text = st["title"]
		body.text = st["body"]
		prev_btn.disabled = (_tut_step <= 0)
		next_btn.text = "Start Fight" if _tut_step >= tut_steps.size() - 1 else "Next"

	prev_btn.pressed.connect(func():
		_tut_step = maxi(0, _tut_step - 1)
		render.call()
	)
	next_btn.pressed.connect(func():
		if _tut_step >= tut_steps.size() - 1:
			_tut_layer.queue_free()
			_tut_layer = null
		else:
			_tut_step += 1
			render.call()
	)
	skip_btn.pressed.connect(func():
		_tut_layer.queue_free()
		_tut_layer = null
	)
	_tut_step = 0
	render.call()

func _unhandled_input(event: InputEvent) -> void:
	if inspect_overlay != null and inspect_overlay.visible:
		if (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE) or (event is InputEventMouseButton and event.pressed):
			_close_card_inspect()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _pinned_intent_card != null:
			_unpin_intent_preview()
		elif _pinned_inspector_unit != null:
			_clear_pinned_inspector()
		elif _pending_move_steps <= 0 and _pending_followup_card == null:
			_clear_selection()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _pinned_intent_card != null:
			_unpin_intent_preview()
			get_viewport().set_input_as_handled()
		elif _pinned_inspector_unit != null:
			_clear_pinned_inspector()
			get_viewport().set_input_as_handled()
		elif _pending_move_steps <= 0 and _pending_followup_card == null:
			_clear_selection()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		if selected_card != null and selected_card.has_alt_choice():
			_set_selected_mode(not selected_use_alt)
			get_viewport().set_input_as_handled()
	elif (event is InputEventKey and event.pressed and event.keycode == KEY_P) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE):
		if hex_field != null and hex_field.has_cell(hex_field.hovered_cell):
			NetworkManager.send_ping(hex_field.hovered_cell)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R:
		if is_player_turn and not combat_over and energy >= 1 and NetworkManager.is_multiplayer:
			for pid in coop_players.keys():
				var ally: Player = coop_players[pid]
				if is_instance_valid(ally) and ally != player and ally.hp <= 0:
					if hex_field.hex_distance(player.board_pos, ally.board_pos) <= 1:
						energy -= 1
						NetworkManager.request_revive(int(pid))
						_refresh_hud()
						get_viewport().set_input_as_handled()
						break

func _finish_end_turn_after_discard() -> void:
	if NetworkManager.is_multiplayer:
		if active_actor_peer != multiplayer.get_unique_id():
			return
		if GameStateNode.has_relic(&"hourglass_ash") and energy > 0:
			_saved_energy_for_next_turn = mini(1, energy)
		is_player_turn = false
		end_turn_btn.disabled = true
		_clear_selection()
		_apply_unplayed_obsession_penalties()
		_apply_end_of_turn_reverts()
		var needed_mp := maxi(0, TARGET_HAND_SIZE - current_hand.size())
		if needed_mp > 0:
			draw_cards(needed_mp)
		var new_wt: int = player.turn_order_value + player.base_turn_weight + _get_hand_weight()
		NetworkManager.request_end_turn(new_wt)
		return
	if GameStateNode.has_relic(&"hourglass_ash") and energy > 0:
		_saved_energy_for_next_turn = mini(1, energy)
	is_player_turn = false
	end_turn_btn.disabled = true
	_clear_selection()
	_apply_unplayed_obsession_penalties()
	_apply_end_of_turn_reverts()

	# Refill hand up to TARGET_HAND_SIZE (5) instead of discarding everything
	var needed := maxi(0, TARGET_HAND_SIZE - current_hand.size())
	if needed > 0:
		draw_cards(needed)
	if _extra_turn_queued:
		_extra_turn_queued = false
		turn_number += 1
		_start_player_turn(false)
		return
	var hand_wt := _get_hand_weight()
	_turn_seq_counter += 1
	player.last_turn_seq = _turn_seq_counter
	player.turn_order_value += player.base_turn_weight + hand_wt
	_refresh_hud()
	EventBus.turn_changed.emit(false, turn_number)
	await _advance_turn_order()

func _open_hand_discard_picker(to_discard: int) -> void:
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
	panel.custom_minimum_size = Vector2(1260, 620)
	center.add_child(panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	panel.add_child(pv)

	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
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

	var remaining := [to_discard]
	var rebuild: Callable
	rebuild = func():
		hdr.text = "Hand Limit (%d) Exceeded — Discard %d more card%s" % [MAX_HAND_SIZE, remaining[0], "" if remaining[0] == 1 else "s"]
		for ch in grid.get_children():
			ch.queue_free()
		for i in range(current_hand.size()):
			var c: Card = current_hand[i]
			var ui := CardUI.new()
			ui.setup(c, true)
			var idx := i
			ui.clicked.connect(func(_cu):
				if idx < current_hand.size():
					discard_pile.append(current_hand[idx])
					current_hand.remove_at(idx)
					remaining[0] -= 1
					hand.display_hand(current_hand, energy)
					_refresh_hud()
					if remaining[0] <= 0 or current_hand.size() <= MAX_HAND_SIZE:
						picker_layer.queue_free()
						_finish_end_turn_after_discard()
					else:
						rebuild.call()
			)
			grid.add_child(ui)
	rebuild.call()

func _on_end_turn_pressed() -> void:
	if combat_over:
		return
	if _placement_phase and NetworkManager.is_multiplayer:
		if NetworkManager.is_host:
			NetworkManager.finish_placement_phase()
		return
	if not is_player_turn:
		return
	if NetworkManager.is_multiplayer and active_actor_peer != multiplayer.get_unique_id():
		return
	if _pending_followup_card != null:
		_clear_followup()
		_clear_selection()
	if _pending_move_steps > 0:
		_finish_pending_move()
	if current_hand.size() > MAX_HAND_SIZE:
		_open_hand_discard_picker(current_hand.size() - MAX_HAND_SIZE)
		return
	await _finish_end_turn_after_discard()

func _find_peer_for_player(u: Unit) -> int:
	for pid in coop_players.keys():
		if coop_players[pid] == u:
			return int(pid)
	return -1

func _all_coop_players_dead() -> bool:
	if coop_players.is_empty():
		return not is_instance_valid(player) or player.hp <= 0
	for p in coop_players.values():
		if is_instance_valid(p) and p.hp > 0:
			return false
	return true

func _choose_target_player(enemy: Unit, from: Vector2i, max_reach: int = -1) -> Player:
	return CombatEnemyAI.choose_target_player(enemy, from, hex_field, player, coop_players, max_reach)

func _find_nearest_living_player(from: Vector2i) -> Player:
	return _choose_target_player(null, from)

func _is_actor_before(a: Unit, b: Unit) -> bool:
	if a.turn_order_value != b.turn_order_value:
		return a.turn_order_value < b.turn_order_value
	# Tie-breaker: unit with the biggest distance to its previous turn (smallest last_turn_seq) acts first.
	if a.last_turn_seq != b.last_turn_seq:
		return a.last_turn_seq < b.last_turn_seq
	if a.is_player != b.is_player:
		return a.is_player
	return false

func _get_next_actor() -> Unit:
	var best: Unit = null
	if NetworkManager.is_multiplayer and coop_players.size() > 0:
		for pid in NetworkManager.get_ordered_peer_ids():
			var cp: Player = coop_players.get(pid, null)
			if is_instance_valid(cp) and cp.hp > 0:
				if best == null or _is_actor_before(cp, best):
					best = cp
	elif is_instance_valid(player) and player.hp > 0:
		best = player
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.hp <= 0:
			continue
		if best == null or _is_actor_before(enemy, best):
			best = enemy
	return best

func _advance_turn_order() -> void:
	while not combat_over:
		var actor := _get_next_actor()
		if actor == null:
			return
		if actor.is_player:
			if NetworkManager.is_multiplayer:
				active_actor_peer = _find_peer_for_player(actor)
				if NetworkManager.is_host:
					NetworkManager.sync_active_peer(active_actor_peer)
			else:
				turn_number += 1
				_start_player_turn(false)
			return
		# In multiplayer, only the host executes enemy AI and broadcasts the authoritative action.
		if NetworkManager.is_multiplayer and not NetworkManager.is_host:
			is_player_turn = false
			end_turn_btn.disabled = true
			hint_label.text = "%s is acting (host)..." % actor.unit_name
			_refresh_hud()
			return
		hint_label.text = "%s is acting..." % actor.unit_name
		_set_active_turn_unit(actor)
		_refresh_hud()
		if NetworkManager.is_multiplayer and NetworkManager.is_host:
			await _run_host_enemy_turn(actor)
		else:
			await _run_single_enemy_turn(actor)
			if is_instance_valid(actor) and actor.hp > 0:
				_turn_seq_counter += 1
				actor.last_turn_seq = _turn_seq_counter
				actor.redraw_enemy_hand(actor.hand_size)
				actor.turn_order_value += actor.base_turn_weight + actor.get_enemy_hand_weight()
		_active_intent_enemy = null
		_active_intent_card = null
		_set_active_turn_unit(null)
		_refresh_hud()

func _run_host_enemy_turn(enemy: Unit) -> void:
	if combat_over or not is_instance_valid(enemy) or enemy.hp <= 0:
		return
	var enemy_idx := enemies.find(enemy)
	if enemy_idx < 0:
		return

	var cards_count := maxi(1, enemy.enemy_hand.size())
	var sim_pos := enemy.board_pos
	for c_idx in range(cards_count):
		if combat_over or not is_instance_valid(enemy) or enemy.hp <= 0:
			return
		var is_first := (c_idx == 0)
		var is_last := (c_idx == cards_count - 1)
		var active_card: Card = enemy.enemy_hand[c_idx] if c_idx < enemy.enemy_hand.size() else null

		var action: Dictionary = {
			"is_first_card": is_first,
			"is_last_card": is_last,
			"card_idx": c_idx,
			"detonate": is_first and hex_field.telegraphed_cells.size() > 0,
			"moved": false,
			"move_cell": sim_pos,
			"elusive_peer": -1,
			"elusive_cell": Vector2i.ZERO,
			"attacked": false,
			"target_peer": -1,
			"damage": 0,
			"mirror_dmg": 0,
			"thorns_dmg": 0,
			"telegraph_cells": [],
			"telegraph_dmg": 0,
			"active_card_id": active_card.get_effective_id() if active_card != null else &"",
			"next_hand_ids": [],
			"new_turn_order_value": enemy.turn_order_value,
		}

		var c_info := _inspect_enemy_card(enemy, active_card)
		var card_move: int = int(c_info["move_steps"])
		var card_has_atk: bool = bool(c_info["has_attack"])
		var card_dmg: int = int(c_info["damage"]) + enemy.strength
		var card_rng: int = int(c_info["range"])

		var target_player := _choose_target_player(enemy, sim_pos, card_rng if (card_has_atk and card_move == 0) else -1)
		if target_player != null:
			var target_pos := target_player.board_pos
			var dist := hex_field.hex_distance(sim_pos, target_pos)
			# ONLY move if this card actually has a Move effect (step up to card_move hexes, stop when in range)
			for _s in range(card_move):
				if card_has_atk and dist <= card_rng:
					break
				var step_cell := _find_best_step_toward(sim_pos, target_pos, enemy)
				if step_cell == sim_pos:
					break
				action["moved"] = true
				action["move_cell"] = step_cell
				sim_pos = step_cell
				dist = hex_field.hex_distance(sim_pos, target_pos)
				if dist == 1 and target_player.elusive > 0:
					var slip_cell := _pick_elusive_cell(sim_pos, target_player)
					if slip_cell != target_pos:
						action["elusive_peer"] = _find_peer_for_player(target_player)
						action["elusive_cell"] = slip_cell
						target_pos = slip_cell
						dist = hex_field.hex_distance(sim_pos, target_pos)

			if card_has_atk and dist > card_rng:
				var fallback_p := _choose_target_player(enemy, sim_pos, card_rng)
				if fallback_p != null and hex_field.hex_distance(sim_pos, fallback_p.board_pos) <= card_rng:
					target_player = fallback_p
					target_pos = fallback_p.board_pos
					dist = hex_field.hex_distance(sim_pos, target_pos)

			# Broadcast card target so clients execute the exact same CardEffectHandler.execute_card()
			if dist <= card_rng and is_instance_valid(target_player) and target_player.hp > 0:
				action["execute_card"] = true
				action["target_peer"] = _find_peer_for_player(target_player)
				action["target_cell"] = target_pos
				action["attacked"] = card_has_atk
			elif card_has_atk and is_last and enemy.enemy_tier >= Unit.EnemyTier.ELITE and hex_field.telegraphed_cells.is_empty():
				var t_cells: Array[Vector2i] = [target_player.board_pos]
				if active_card != null:
					var att := active_card.get_primary_target_type(false)
					if att != null and att.area_type != TargetType.AreaType.SINGLE:
						t_cells = att.get_affected_cells(sim_pos, target_player.board_pos, hex_field)
				action["telegraph_cells"] = t_cells
				action["telegraph_dmg"] = card_dmg

		if is_last:
			enemy.redraw_enemy_hand(enemy.hand_size)
			var next_ids: Array = []
			for c in enemy.enemy_hand:
				if c != null:
					next_ids.append(c.get_effective_id())
			action["next_hand_ids"] = next_ids
			action["new_turn_order_value"] = enemy.turn_order_value + enemy.base_turn_weight + enemy.get_enemy_hand_weight()

		NetworkManager.sync_enemy_turn(enemy_idx, action)
		var tree := get_tree()
		if tree != null and is_inside_tree():
			var wait_s := (1.45 if is_last else 1.35) if quick_turns else (4.20 if is_last else 4.50)
			await tree.create_timer(wait_s).timeout
	if not combat_over:
		_broadcast_full_state(true)

func _on_coop_enemy_turn_synced(enemy_index: int, action: Dictionary) -> void:
	if combat_over or enemy_index < 0 or enemy_index >= enemies.size():
		return
	var enemy: Unit = enemies[enemy_index]
	if not is_instance_valid(enemy) or enemy.hp <= 0:
		return

	var is_first_card: bool = bool(action.get("is_first_card", true))
	var is_last_card: bool = bool(action.get("is_last_card", true))
	var c_idx: int = int(action.get("card_idx", 0))

	if is_first_card:
		_set_active_turn_unit(enemy)
		_apply_boss_turn_scaling(enemy)
		enemy.reset_shield()
		enemy.tick_turn_statuses()
		enemy._boss_turn_counter += 1
		if enemy.cleanse_every > 0 and (enemy._boss_turn_counter % enemy.cleanse_every) == 0:
			if enemy.burn > 0 or enemy.vulnerable > 0:
				enemy.burn = 0
				enemy.vulnerable = 0
				enemy.queue_redraw()
				hint_label.text = "%s cleanses all debuffs!" % enemy.unit_name
		if enemy.add_burden_every > 0 and (enemy._boss_turn_counter % enemy.add_burden_every) == 0:
			draw_pile.append(CardLibrary.create_burden())
			draw_pile.shuffle()
			hint_label.text = "%s shuffled a Burden into your draw pile!" % enemy.unit_name
		if enemy.add_obsession_every > 0 and (enemy._boss_turn_counter % enemy.add_obsession_every) == 0:
			draw_pile.append(CardLibrary.create_obsession())
			draw_pile.shuffle()
			hint_label.text = "%s slipped an Obsession into your draw pile!" % enemy.unit_name
		if enemy.ignite_hex_every > 0 and (enemy._boss_turn_counter % enemy.ignite_hex_every) == 0:
			if not NetworkManager.is_multiplayer or NetworkManager.is_host:
				_ignite_random_empty_hex(enemy)
		enemy.tick_burn()
		if not is_instance_valid(enemy) or enemy.hp <= 0:
			if NetworkManager.is_multiplayer and not NetworkManager.is_host:
				_advance_turn_order()
			return

	var ec: Card = null
	var act_id := StringName(action.get("active_card_id", &""))
	if act_id != &"":
		ec = CardLibrary.get_card_by_id(act_id)
	if ec == null and c_idx < enemy.enemy_hand.size():
		ec = enemy.enemy_hand[c_idx]
	if ec != null:
		var e_col: Color = enemy.sin_color.lightened(0.25)
		_record_played_card_history(enemy.unit_name.split(" ")[0], e_col, ec, false, false)
		_animate_played_card_banner(enemy.unit_name, e_col, ec, true)

	if bool(action.get("detonate", false)) and hex_field.telegraphed_cells.size() > 0:
		hex_field.detonate_telegraphs()

	if bool(action.get("moved", false)):
		var move_cell: Vector2i = action.get("move_cell", enemy.board_pos)
		if hex_field.has_cell(move_cell):
			enemy.move_to_cell(move_cell)
			hex_field._apply_hazard_on_entry(enemy, move_cell)

	var elusive_peer: int = int(action.get("elusive_peer", -1))
	if elusive_peer >= 0:
		var ep: Player = coop_players.get(elusive_peer, null)
		var elv_cell: Vector2i = action.get("elusive_cell", Vector2i.ZERO)
		if is_instance_valid(ep) and ep.hp > 0 and hex_field.has_cell(elv_cell):
			ep.elusive = maxi(0, ep.elusive - 1)
			ep.move_to_cell(elv_cell)
			ep.hexes_moved_this_turn += 1
			hex_field._apply_hazard_on_entry(ep, elv_cell)
			if sfx != null:
				sfx.play("move")
			hint_label.text = "Elusive! %s slipped away from %s!" % [ep.unit_name, enemy.unit_name]

	if bool(action.get("execute_card", false)) and is_instance_valid(enemy) and enemy.hp > 0 and ec != null:
		var t_peer: int = int(action.get("target_peer", -1))
		var target_player: Player = coop_players.get(t_peer, null)
		var target_cell: Vector2i = action.get("target_cell", target_player.board_pos if is_instance_valid(target_player) else enemy.board_pos)
		_execute_enemy_card_action(enemy, ec, target_player, target_cell, bool(action.get("attacked", false)))
	elif ec != null and is_instance_valid(enemy) and enemy.hp > 0:
		# Still execute pure self-effects (Shield / Heal / Strength / Temp HP / Thorns) when out of target range
		_execute_enemy_self_effects(enemy, ec)
	# Synced hit-and-run retreat (e.g. Shackled Prisoner once unleashed)
	if ec != null and is_instance_valid(enemy) and enemy.hp > 0:
		var ec_info := _inspect_enemy_card(enemy, ec)
		var r_steps: int = int(ec_info.get("retreat_steps", 0))
		if r_steps > 0:
			var t_peer_r: int = int(action.get("target_peer", -1))
			var tp_r: Player = coop_players.get(t_peer_r, null)
			if is_instance_valid(tp_r):
				for _rs in range(r_steps):
					var away_c := _find_best_step_away(enemy.board_pos, tp_r.board_pos, enemy)
					if away_c == enemy.board_pos:
						break
					enemy.move_to_cell(away_c)
					hex_field._apply_hazard_on_entry(enemy, away_c)
					if not is_instance_valid(enemy) or enemy.hp <= 0:
						break
	var t_cells_raw: Array = action.get("telegraph_cells", [])
	if t_cells_raw.size() > 0:
		var t_cells: Array[Vector2i] = []
		for c in t_cells_raw:
			t_cells.append(c as Vector2i)
		hex_field.set_telegraph(t_cells, int(action.get("telegraph_dmg", 0)))
		hint_label.text = "%s telegraphs a strike! Move off the red hexes!" % enemy.unit_name

	if is_last_card and is_instance_valid(enemy) and enemy.hp > 0:
		_turn_seq_counter += 1
		enemy.last_turn_seq = _turn_seq_counter
		enemy.turn_order_value = int(action.get("new_turn_order_value", enemy.turn_order_value))
		if not NetworkManager.is_host:
			var synced_hand: Array[Card] = []
			for cid in action.get("next_hand_ids", []):
				var card_obj := CardLibrary.get_card_by_id(StringName(cid))
				if card_obj != null:
					synced_hand.append(card_obj)
			if synced_hand.size() > 0:
				enemy.enemy_hand = synced_hand
		enemy.active_card_index = -1

	_active_intent_enemy = null
	_active_intent_card = null
	_refresh_hud()

	# Host owns turn-order advancement after every enemy turn; clients simply wait for rpc_sync_active_peer.
	if NetworkManager.is_multiplayer and not NetworkManager.is_host:
		return

func _ignite_random_empty_hex(enemy: Unit) -> void:
	CombatEnemyAI.ignite_random_empty_hex(enemy, hex_field, hint_label)
	hex_field.sync_hazard_fx()

func _apply_boss_turn_scaling(enemy: Unit) -> void:
	CombatEnemyAI.apply_boss_turn_scaling(enemy, hint_label)

func _run_single_enemy_turn(enemy: Unit) -> void:
	if combat_over or not is_instance_valid(enemy) or enemy.hp <= 0:
		return
	_apply_boss_turn_scaling(enemy)
	enemy.reset_shield()
	enemy.tick_turn_statuses()
	enemy._boss_turn_counter += 1
	if enemy.cleanse_every > 0 and (enemy._boss_turn_counter % enemy.cleanse_every) == 0:
		if enemy.burn > 0 or enemy.vulnerable > 0:
			enemy.burn = 0
			enemy.vulnerable = 0
			enemy.queue_redraw()
			hint_label.text = "%s cleanses all debuffs!" % enemy.unit_name
	if enemy.add_burden_every > 0 and (enemy._boss_turn_counter % enemy.add_burden_every) == 0:
		draw_pile.append(CardLibrary.create_burden())
		draw_pile.shuffle()
		hint_label.text = "%s shuffled a Burden into your draw pile!" % enemy.unit_name
	if enemy.add_obsession_every > 0 and (enemy._boss_turn_counter % enemy.add_obsession_every) == 0:
		draw_pile.append(CardLibrary.create_obsession())
		draw_pile.shuffle()
		hint_label.text = "%s slipped an Obsession into your draw pile!" % enemy.unit_name
	if enemy.ignite_hex_every > 0 and (enemy._boss_turn_counter % enemy.ignite_hex_every) == 0:
		_ignite_random_empty_hex(enemy)
	enemy.tick_burn()
	if not is_instance_valid(enemy) or enemy.hp <= 0:
		return

	# Play ALL cards in the enemy's hand (Bosses draw & play 3 cards per turn!)
	_active_intent_enemy = enemy
	var cards_count := maxi(1, enemy.enemy_hand.size())
	for c_idx in range(cards_count):
		if combat_over or not is_inside_tree() or not is_instance_valid(player) or not is_instance_valid(enemy) or enemy.hp <= 0:
			return
		var is_first := (c_idx == 0)
		var is_last := (c_idx == cards_count - 1)
		if c_idx < enemy.enemy_hand.size() and enemy.enemy_hand[c_idx] != null:
			enemy.active_card_index = c_idx
			var active_card: Card = enemy.enemy_hand[c_idx]
			_active_intent_card = active_card
			# Top-right fly-in banner handles active card display (keep left preview panel for hover/click inspection)
			var e_col: Color = enemy.sin_color.lightened(0.25)
			_record_played_card_history(enemy.unit_name.split(" ")[0], e_col, active_card, false, false)
			_animate_played_card_banner(enemy.unit_name, e_col, active_card, true)
		_refresh_enemy_intents()

		var tree := get_tree()
		if tree == null or not is_inside_tree():
			return
		await tree.create_timer(0.75 if quick_turns else 1.40).timeout
		if combat_over or not is_inside_tree() or not is_instance_valid(player) or not is_instance_valid(enemy) or enemy.hp <= 0:
			return

		# Detonate any pending telegraphed danger zones when enemy turn starts
		if is_first and hex_field.telegraphed_cells.size() > 0:
			hex_field.detonate_telegraphs()
			_refresh_hud()

		var sp_card: Card = enemy.enemy_hand[c_idx] if c_idx < enemy.enemy_hand.size() else null
		var c_info := _inspect_enemy_card(enemy, sp_card)
		var card_move: int = int(c_info["move_steps"])
		var card_has_atk: bool = bool(c_info["has_attack"])
		var card_dmg: int = int(c_info["damage"]) + enemy.strength
		var card_rng: int = int(c_info["range"])

		var target_player := _choose_target_player(enemy, enemy.board_pos, card_rng if (card_has_atk and card_move == 0) else -1)
		if target_player == null:
			return
		var dist := hex_field.hex_distance(enemy.board_pos, target_player.board_pos)
		# ONLY move if this card actually has a Move effect
		for _s in range(card_move):
			if card_has_atk and dist <= card_rng:
				break
			var step_cell := _find_best_step_toward(enemy.board_pos, target_player.board_pos, enemy)
			if step_cell == enemy.board_pos:
				break
			enemy.move_to_cell(step_cell)
			hex_field._apply_hazard_on_entry(enemy, step_cell)
			tree = get_tree()
			if tree == null or not is_inside_tree():
				return
			await tree.create_timer(0.24).timeout
			if combat_over or not is_inside_tree() or not is_instance_valid(target_player) or not is_instance_valid(enemy) or enemy.hp <= 0:
				return
			dist = hex_field.hex_distance(enemy.board_pos, target_player.board_pos)
			if dist == 1 and _try_trigger_elusive(enemy, target_player):
				dist = hex_field.hex_distance(enemy.board_pos, target_player.board_pos)

		if card_has_atk and dist > card_rng:
			var fallback_p := _choose_target_player(enemy, enemy.board_pos, card_rng)
			if fallback_p != null and hex_field.hex_distance(enemy.board_pos, fallback_p.board_pos) <= card_rng:
				target_player = fallback_p
				dist = hex_field.hex_distance(enemy.board_pos, target_player.board_pos)

		# Execute the enemy's real card through the shared CardEffectHandler pipeline!
		if sp_card != null and dist <= card_rng and is_instance_valid(target_player) and target_player.hp > 0:
			var is_tut_ally := GameStateNode.is_tutorial_mode and GameStateNode.tutorial_kind == "mp_targeting" and target_player != player
			var saved_ally_hp := target_player.hp
			var saved_ally_shd := target_player.shield
			var saved_ally_tmp := target_player.temp_hp
			var saved_ally_vuln := target_player.vulnerable
			if is_tut_ally:
				target_player.temp_hp += 100
			_execute_enemy_card_action(enemy, sp_card, target_player, target_player.board_pos, card_has_atk)
			if is_tut_ally and is_instance_valid(target_player):
				target_player.hp = saved_ally_hp
				target_player.shield = saved_ally_shd
				target_player.temp_hp = saved_ally_tmp
				target_player.vulnerable = saved_ally_vuln
				target_player._spawn_floating_text("ALLY TARGETED (SAFE!)", Color(0.45, 0.96, 0.62))
				target_player.queue_redraw()
			_refresh_hud()
			tree = get_tree()
			if tree == null or not is_inside_tree():
				return
			# Hit-and-run retreat (e.g. Shackled Prisoner once unleashed!)
			var retreat_steps: int = int(c_info.get("retreat_steps", 0))
			if retreat_steps > 0 and is_instance_valid(enemy) and enemy.hp > 0 and is_instance_valid(target_player):
				for _r in range(retreat_steps):
					var away_cell := _find_best_step_away(enemy.board_pos, target_player.board_pos, enemy)
					if away_cell == enemy.board_pos:
						break
					enemy.move_to_cell(away_cell)
					hex_field._apply_hazard_on_entry(enemy, away_cell)
					tree = get_tree()
					if tree == null or not is_inside_tree():
						return
					await tree.create_timer(0.20).timeout
					if combat_over or not is_instance_valid(enemy) or enemy.hp <= 0:
						return
			var wait_sp := (0.70 if is_last else 1.15) if quick_turns else (2.40 if is_last else 4.20)
			await tree.create_timer(wait_sp).timeout
			if not is_inside_tree():
				return
		else:
			if sp_card != null:
				_execute_enemy_self_effects(enemy, sp_card)
			if card_has_atk and is_last and enemy.enemy_tier >= Unit.EnemyTier.ELITE and hex_field.telegraphed_cells.is_empty():
				var warn_cells: Array[Vector2i] = [target_player.board_pos]
				if sp_card != null:
					var att := sp_card.get_primary_target_type(false)
					if att != null and att.area_type != TargetType.AreaType.SINGLE:
						warn_cells = att.get_affected_cells(enemy.board_pos, target_player.board_pos, hex_field)
				hex_field.set_telegraph(warn_cells, card_dmg)
				hint_label.text = "%s telegraphs a strike! Move off the red hexes!" % enemy.unit_name

	if is_instance_valid(enemy):
		enemy.active_card_index = -1
	_active_intent_card = null
	if _pinned_intent_card == null:
		_hide_intent_preview()

func _find_best_step_away(from: Vector2i, threat: Vector2i, mover: Unit = null) -> Vector2i:
	return CombatEnemyAI.find_best_step_away(from, threat, hex_field, mover)

func _find_best_step_toward(from: Vector2i, goal: Vector2i, mover: Unit = null) -> Vector2i:
	return CombatEnemyAI.find_best_step_toward(from, goal, hex_field, mover)

func _clear_played_history() -> void:
	_played_history_entries.clear()
	if played_history_list != null:
		for c in played_history_list.get_children():
			c.queue_free()

func _record_played_card_history(actor_name: String, actor_color: Color, card: Card, use_alt: bool = false, is_remote_coop: bool = false) -> void:
	if card == null or played_history_list == null:
		return
	var entry := {
		"actor": actor_name,
		"color": actor_color,
		"card": card,
		"use_alt": use_alt,
		"is_remote_coop": is_remote_coop,
	}
	_played_history_entries.append(entry)
	while _played_history_entries.size() > 60:
		_played_history_entries.pop_front()
		if played_history_list.get_child_count() > 0:
			var old := played_history_list.get_child(0)
			played_history_list.remove_child(old)
			old.queue_free()

	var row := Button.new()
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.focus_mode = Control.FOCUS_NONE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size = Vector2(268, 28)
	var sin_col: Color = Card.SIN_COLORS.get(card.sins[0], Color(0.88, 0.85, 0.78)) if card.sins.size() > 0 else Color(0.88, 0.85, 0.78)
	var alt_tag := " [Alt]" if use_alt else ""
	var prefix := "★ " if is_remote_coop else ""
	row.text = "%s%s: %s%s  (Wt %d)" % [prefix, actor_name, card.name, alt_tag, card.weight]
	row.add_theme_font_size_override("font_size", 12)
	row.modulate = actor_color.lerp(sin_col, 0.35) if not is_remote_coop else Color(0.65, 0.94, 1.0)
	row.tooltip_text = "%s — %s\nCost: %d | Weight: %d | %s\n%s\n(Click to inspect)" % [
		actor_name,
		card.name,
		card.cost,
		card.weight,
		card.rarity,
		card.get_description_for_mode(use_alt),
	]
	row.pressed.connect(func(): _on_card_right_clicked(null, card))
	played_history_list.add_child(row)
	# Scroll to bottom on next frame so the newest played card is always visible
	call_deferred("_scroll_played_history_to_bottom")

func _scroll_played_history_to_bottom() -> void:
	if played_history_scroll != null:
		var bar := played_history_scroll.get_v_scroll_bar()
		if bar != null:
			played_history_scroll.scroll_vertical = int(bar.max_value)

func _animate_played_card_banner(actor_name: String, actor_color: Color, card: Card, from_left: bool = true) -> void:
	if card == null or not is_inside_tree():
		return
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 18
	add_child(fx_layer)

	var holder := VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", 4)
	fx_layer.add_child(holder)

	var lbl := Label.new()
	lbl.text = "%s PLAYS" % actor_name.to_upper()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.modulate = actor_color
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)

	var card_ui := CardUI.new()
	card_ui.setup(card, true)
	card_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(card_ui)

	var start_pos := Vector2(180, 320) if from_left else Vector2(860, 120)
	var mid_pos := Vector2(1612, 98)
	var end_pos := Vector2(1720, 610)
	holder.position = start_pos
	holder.scale = Vector2(0.85, 0.85)
	holder.modulate = Color(1, 1, 1, 0.0)

	# Use explicit parallel() calls (not set_parallel(true)) so the 4.5s hold NEVER runs simultaneously with the fade-out!
	var hold_s := 1.10 if quick_turns else 4.50
	var tw := create_tween()
	tw.tween_property(holder, "position", mid_pos, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "scale", Vector2(1.32, 1.32), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(holder, "modulate:a", 1.0, 0.18)
	tw.tween_interval(hold_s)
	tw.tween_property(holder, "position", end_pos, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(holder, "scale", Vector2(0.20, 0.20), 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(holder, "modulate:a", 0.0, 0.28)
	tw.tween_callback(fx_layer.queue_free)

func _animate_unit_lunge(attacker: Unit, target_world_pos: Vector2) -> void:
	if not is_instance_valid(attacker):
		return
	var orig := attacker.get_visual_position(hex_field, attacker.board_pos) if hex_field != null else attacker.position
	var dir := (target_world_pos - orig).normalized()
	if dir == Vector2.ZERO:
		return
	if attacker._tween and attacker._tween.is_valid():
		attacker._tween.kill()
	attacker.face_world_pos(target_world_pos)
	attacker.play_anim("attack")
	attacker.position = orig
	attacker._tween = attacker.create_tween()
	attacker._tween.tween_property(attacker, "position", orig + dir * 24.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	attacker._tween.tween_property(attacker, "position", orig, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _on_unit_died(unit: Unit) -> void:
	if unit == player or (unit != null and unit.is_player):
		if unit != player and GameStateNode.is_tutorial_mode and GameStateNode.tutorial_kind == "mp_targeting":
			return
		if unit == player:
			GameStateNode.current_hp = 0
		if not NetworkManager.is_multiplayer or _all_coop_players_dead():
			combat_over = true
			if end_turn_btn != null:
				end_turn_btn.disabled = true
			_clear_selection()
			if sfx != null:
				sfx.play("check_fail")
			GameStateNode.set_run_outcome(false, "")
			level_ended.emit(false, GameStateNode.souls)
			_play_defeat_sequence()
		else:
			hint_label.text = "%s has fallen! Fight on!" % unit.unit_name
		return
	if enemies.has(unit):
		GameStateNode.record_stat("enemies_slain", 1)
		if unit.is_large_boss():
			GameStateNode.record_boss_defeated(unit.unit_name)
		if unit.stolen_souls > 0:
			var refund := unit.stolen_souls
			unit.stolen_souls = 0
			GameStateNode.souls += refund
			if hint_label != null:
				hint_label.text = "%s slain! Recovered %d stolen Souls!" % [unit.unit_name, refund]
			if sfx != null:
				sfx.play("coin")
		if sfx != null:
			sfx.play("death")
		enemies.erase(unit)
		unit.play_death_dissolve()
		# Any unit summoned by this enemy dies with its summoner
		for other in enemies.duplicate():
			if is_instance_valid(other) and other.summoned_by == unit and other.hp > 0:
				other.summoned_by = null
				other.take_damage(other.hp + other.shield)
		# Prune any freed/dead references so victory always triggers reliably
		enemies = enemies.filter(func(e): return is_instance_valid(e) and e.hp > 0)
		if GameStateNode.has_relic(&"executioners_coin") and not _exec_coin_triggered_this_turn:
			_exec_coin_triggered_this_turn = true
			add_energy(1)
		if active_powers.get(AddPowerEffect.PowerType.EXTRA_TURN_ON_KILL, 0) > 0 and not enemies.is_empty():
			_extra_turn_queued = true
			hint_label.text = "Relentless Pursuit! You will take another turn!"
	if enemies.is_empty() and not combat_over:
		if NetworkManager.is_multiplayer:
			if NetworkManager.is_host:
				NetworkManager.sync_combat_victory()
		else:
			_trigger_victory_sequence()

func _on_unit_fled(unit: Unit) -> void:
	if not is_instance_valid(unit) or not enemies.has(unit):
		return
	var lost_souls := unit.stolen_souls
	if hex_field != null:
		hex_field.unregister_unit(unit)
	enemies.erase(unit)
	unit._spawn_floating_text("FLED!", Color(1.0, 0.78, 0.30))
	unit.queue_free()
	enemies = enemies.filter(func(e): return is_instance_valid(e) and e.hp > 0)
	if hint_label != null:
		if lost_souls > 0:
			hint_label.text = "%s fled with %d of your Souls!" % [unit.unit_name, lost_souls]
		else:
			hint_label.text = "%s fled combat!" % unit.unit_name
	_refresh_hud()
	if enemies.is_empty() and not combat_over:
		if NetworkManager.is_multiplayer:
			if NetworkManager.is_host:
				NetworkManager.sync_combat_victory()
		else:
			_trigger_victory_sequence()

func _trigger_victory_sequence() -> void:
	combat_over = true
	if sfx != null:
		sfx.fade_music(-24.0, 1.0)
	if end_turn_btn != null:
		end_turn_btn.disabled = true
	_clear_selection()
	GameStateNode.record_stat("combats_won", 1)
	GameStateNode.current_hp = mini(player.hp, GameStateNode.max_hp)
	if NetworkManager.is_multiplayer:
		NetworkManager.sync_local_player_hp(GameStateNode.current_hp, GameStateNode.max_hp, GameStateNode.bonus_strength)
	GameStateNode.mark_level_cleared(level)
	var unlocked_secret_act := (level != null and level.is_boss and level.act_number == 3 and GameStateNode.can_enter_secret_act() and not GameStateNode.run_won)
	if level != null and level.is_boss and not unlocked_secret_act:
		var ending := "Apotheosis" if (level.act_number >= 4 and GameStateNode.can_enter_secret_act()) else ("Redemption" if GameStateNode.corruption <= 3 else "Damnation")
		GameStateNode.set_run_outcome(true, ending)
	level_ended.emit(true, GameStateNode.souls)

	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_show_victory_overlay()
		return

	# Let the final enemy's death dissolve & impact settle while showing a brief Victory crest
	var is_boss_win := level != null and level.is_boss
	if hint_label != null:
		hint_label.text = "BOSS VANQUISHED!" if is_boss_win else "CHAMBER CLEARED!"
	var banner_layer := CanvasLayer.new()
	banner_layer.layer = 19
	add_child(banner_layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_layer.add_child(center)
	var lbl := Label.new()
	lbl.text = "BOSS VANQUISHED" if is_boss_win else "VICTORY"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 58 if is_boss_win else 52)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.05, 0.95))
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.modulate.a = 0.0
	lbl.scale = Vector2(0.84, 0.84)
	lbl.pivot_offset = Vector2(240, 36)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(lbl)

	var hold_t := 0.72 if quick_turns else (1.25 if is_boss_win else 0.95)
	var tw := create_tween()
	tw.tween_interval(0.18)
	tw.tween_callback(func():
		if sfx != null:
			sfx.play("coin")
	)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "scale", Vector2(1.0, 1.0), 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold_t * 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.24)
	tw.tween_callback(func():
		if is_instance_valid(banner_layer):
			banner_layer.queue_free()
		if is_inside_tree():
			_show_victory_overlay()
	)

func _play_defeat_sequence() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_show_defeat_overlay()
		return
	var tw := create_tween()
	tw.tween_interval(0.65)
	tw.tween_callback(func():
		if is_inside_tree():
			_show_defeat_overlay()
	)

func _refresh_hud() -> void:
	var hp_txt := "%d/%d" % [player.hp, player.max_hp] if is_instance_valid(player) else "0/0"
	var str_txt := "  •  STR +%d" % player.strength if (is_instance_valid(player) and player.strength > 0) else ""
	var wt_txt := "  •  Wt %d" % _get_hand_weight()
	stats_label.text = "HP %s%s%s  •  Souls %d" % [hp_txt, str_txt, wt_txt, GameStateNode.souls]
	if moral_meter != null and moral_meter.has_method("refresh"):
		moral_meter.call("refresh")
	energy_label.text = "⚡ %d / %d" % [energy, max_energy]
	if hand != null:
		hand.can_play_turn = (is_player_turn and not combat_over and not _placement_phase)
		hand.cost_discount = next_card_discount
		hand.update_energy(energy)
	pile_label.text = "Deck: %d  •  Hand Wt: %d" % [GameStateNode.deck.size(), _get_hand_weight()]
	if draw_pile_widget != null and discard_pile_widget != null:
		var p_col := player.sin_color if is_instance_valid(player) else Color(0.84, 0.58, 0.96)
		var v_col: Color = Card.SIN_COLORS.get(GameStateNode.venial_sin, Color(0.95, 0.78, 0.35)) if GameStateNode.venial_sin >= 0 else Color(0.74, 0.44, 0.96)
		var char_tex: Texture2D = null
		if is_instance_valid(player) and player._sprite_node != null and player._sprite_node.sprite_frames != null:
			if player._sprite_node.sprite_frames.has_animation("idle"):
				char_tex = player._sprite_node.sprite_frames.get_frame_texture("idle", 0)
		var extra_draw := "Deck: %d  •  Hand Wt: %d" % [GameStateNode.deck.size(), _get_hand_weight()]
		draw_pile_widget.update_state(draw_pile.size(), p_col, v_col, char_tex, null, extra_draw)
		var top_disc: Card = discard_pile[discard_pile.size() - 1] if not discard_pile.is_empty() else null
		discard_pile_widget.update_state(discard_pile.size(), p_col, v_col, char_tex, top_disc, "Deck: %d" % GameStateNode.deck.size())
	_refresh_turn_order_bar()
	_refresh_board_inspector_if_pinned()
	_update_dynamic_combat_music()

func _get_boss_music_path() -> String:
	var sin_t: int = level.sin_type if level != null else -1
	match sin_t:
		Card.Sin.LUST: return "res://assets/music/boss_lust.mp3"
		Card.Sin.GLUTTONY: return "res://assets/music/boss_gluttony.mp3"
		Card.Sin.WRATH: return "res://assets/music/boss_wrath.mp3"
		Card.Sin.ENVY: return "res://assets/music/boss_envy.mp3"
		Card.Sin.GREED: return "res://assets/music/boss_greed.mp3"
		Card.Sin.SLOTH: return "res://assets/music/boss_sloth.mp3"
		Card.Sin.PRIDE: return "res://assets/music/boss_pride.mp3"
		_: return "res://assets/music/boss_theme.mp3"

func _get_combat_music_path(variant: int, low_hp: bool) -> String:
	var v := clampi(variant, 1, 3)
	if low_hp:
		return "res://assets/music/combat_low_%d.mp3" % v
	return "res://assets/music/combat_theme.mp3" if v == 1 else ("res://assets/music/combat_theme_%d.mp3" % v)

func _update_dynamic_combat_music() -> void:
	if sfx == null or combat_over or DisplayServer.get_name() == "headless":
		return
	var is_boss_fight := (level != null and level.is_boss) or GameStateNode.active_node_name == "act_finale"
	if is_boss_fight or not is_instance_valid(player) or player.hp <= 0:
		return
	var hp_ratio := float(player.hp) / float(maxi(1, player.max_hp))
	if not _low_hp_music_active and hp_ratio <= 0.35:
		_low_hp_music_active = true
		sfx.play_music(_get_combat_music_path(_combat_music_variant, true))
	elif _low_hp_music_active and hp_ratio >= 0.45:
		_low_hp_music_active = false
		sfx.play_music(_get_combat_music_path(_combat_music_variant, false))
	_refresh_powers_bar()
	_refresh_relics_bar()
	_refresh_player_status_bar()
	_refresh_enemy_intents()

func _refresh_relics_bar() -> void:
	if relics_bar == null:
		return
	for c in relics_bar.get_children():
		c.queue_free()
	for rid in GameStateNode.relics:
		var rel = _RelicLib.get_relic_by_id(rid)
		if rel != null:
			var r_tex: Texture2D = rel.get_icon() if rel.has_method("get_icon") else null
			relics_bar.add_child(_make_status_pill(rel.name.split(" ")[0] if r_tex != null else (rel.glyph + " " + rel.name.split(" ")[0]), rel.color, "%s (%s): %s" % [rel.name, rel.rarity, rel.description], r_tex))
	for vid in GameStateNode.virtues:
		var v = _RelicLib.get_relic_by_id(vid)
		if v != null:
			var v_tex: Texture2D = v.get_icon() if v.has_method("get_icon") else null
			relics_bar.add_child(_make_status_pill(v.name if v_tex != null else (v.glyph + " " + v.name), Color(0.95, 0.85, 0.88), "VIRTUE — %s: %s" % [v.name, v.description], v_tex))

func _attach_opaque_tooltip(ctrl: Control, tip: String) -> void:
	if ctrl == null:
		return
	ctrl.tooltip_text = ""
	if tip.strip_edges() == "":
		return
	ctrl.mouse_entered.connect(func(): _show_opaque_tooltip(ctrl, tip))
	ctrl.mouse_exited.connect(_hide_opaque_tooltip)
	ctrl.tree_exiting.connect(_hide_opaque_tooltip)

func _show_opaque_tooltip(anchor: Control, tip: String) -> void:
	_hide_opaque_tooltip()
	if tip.strip_edges() == "" or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	_custom_tooltip_layer = CanvasLayer.new()
	_custom_tooltip_layer.layer = 100
	add_child(_custom_tooltip_layer)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.05, 0.02, 0.07, 1.0)
	st.border_color = Color(0.92, 0.76, 0.38, 1.0)
	st.set_border_width_all(2)
	st.set_corner_radius_all(8)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	st.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	st.shadow_size = 10
	st.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = tip
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(340, 0)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88, 1.0))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1.0))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	_custom_tooltip_layer.add_child(panel)

	var position_tip := func():
		if not is_instance_valid(panel) or not is_instance_valid(anchor) or not is_inside_tree():
			return
		var arect := anchor.get_global_rect()
		var vp_size := get_viewport_rect().size
		var tsize := panel.size if panel.size.y > 10.0 else panel.get_combined_minimum_size()
		# Prefer placing to the right of left-column intent panels so it doesn't cover the list
		var x := arect.end.x + 12.0
		if x + tsize.x > vp_size.x - 16.0:
			x = clampf(arect.position.x + (arect.size.x - tsize.x) * 0.5, 16.0, vp_size.x - tsize.x - 16.0)
		var y := clampf(arect.position.y - 6.0, 16.0, vp_size.y - tsize.y - 16.0)
		# Never cover the enlarged enemy card preview popup when it is visible
		if intent_preview_host != null and is_instance_valid(intent_preview_host) and intent_preview_host.visible:
			var prect := intent_preview_host.get_global_rect()
			var tip_rect := Rect2(Vector2(x, y), tsize)
			if tip_rect.intersects(prect.grow(8.0)):
				if prect.end.y + 10.0 + tsize.y <= 702.0:
					x = clampf(prect.position.x, 16.0, vp_size.x - tsize.x - 16.0)
					y = prect.end.y + 10.0
				else:
					x = clampf(prect.end.x + 14.0, 16.0, vp_size.x - tsize.x - 16.0)
					y = clampf(prect.position.y, 84.0, vp_size.y - tsize.y - 16.0)
		panel.position = Vector2(x, y)
	position_tip.call()
	position_tip.call_deferred()

func _hide_opaque_tooltip() -> void:
	if _custom_tooltip_layer != null and is_instance_valid(_custom_tooltip_layer):
		_custom_tooltip_layer.queue_free()
	_custom_tooltip_layer = null

func _make_status_pill(label_text: String, col: Color, tip: String, icon_tex: Texture2D = null) -> PanelContainer:
	var pill := PanelContainer.new()
	_attach_opaque_tooltip(pill, tip)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.94)
	st.border_color = col
	st.border_width_left = 1
	st.border_width_right = 1
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	st.content_margin_left = 7
	st.content_margin_right = 7
	st.content_margin_top = 2
	st.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", st)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(hb)
	if icon_tex != null:
		var ic := TextureRect.new()
		ic.texture = icon_tex
		ic.custom_minimum_size = Vector2(18, 18)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ic)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.modulate = col.lightened(0.32)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)
	return pill

func _refresh_player_status_bar() -> void:
	if player_status_bar == null:
		return
	for c in player_status_bar.get_children():
		c.queue_free()
	if not is_instance_valid(player):
		return
	if player.shield > 0:
		player_status_bar.add_child(_make_status_pill("SHD %d" % player.shield, Color(0.42, 0.84, 0.98), "Shield: Blocks incoming damage until your next turn."))
	if player.strength != 0:
		var st_lbl := "STR +%d" % player.strength if player.strength > 0 else "STR %d" % player.strength
		player_status_bar.add_child(_make_status_pill(st_lbl, Color(1.0, 0.84, 0.32) if player.strength > 0 else Color(0.92, 0.35, 0.45), "Strength: Modifies damage dealt by your attacks."))
	if player.burn > 0:
		player_status_bar.add_child(_make_status_pill("BRN %d" % player.burn, Color(1.0, 0.56, 0.16), "Burn: At turn start, deals full stacks to self and half stacks to all adjacent units, then decays by 1."))
	if unique_sins_this_turn.size() > 0:
		player_status_bar.add_child(_make_status_pill("SINS %d" % unique_sins_this_turn.size(), Color(0.36, 0.88, 0.72), "Sin-ful: Distinct Sins played this turn."))
	if is_instance_valid(player) and player.elusive > 0:
		player_status_bar.add_child(_make_status_pill("ELV %d" % player.elusive, Color(0.95, 0.42, 0.82), "Elusive: When an enemy moves adjacent, automatically slip to a free hex away."))
	if is_instance_valid(player) and player.temp_hp > 0:
		player_status_bar.add_child(_make_status_pill("TMP %d" % player.temp_hp, Color(0.42, 0.92, 0.56), "Temp HP: Absorbed after Shield, before HP. Expires at end of combat."))
	if is_instance_valid(player) and player.thorns > 0:
		player_status_bar.add_child(_make_status_pill("THN %d" % player.thorns, Color(0.92, 0.58, 0.28), "Thorns: Deals this much damage back to attackers. Each time you take HP damage, lose half that damage (rounded up) in Thorns."))
	if is_instance_valid(player) and player.taunt > 0:
		player_status_bar.add_child(_make_status_pill("TNT %d" % player.taunt, Color(1.0, 0.40, 0.40), "Taunt: Enemies prioritize targeting you. Decays by 1 each turn."))
	if is_instance_valid(player) and player.vulnerable > 0:
		player_status_bar.add_child(_make_status_pill("VUL %d" % player.vulnerable, Color(0.95, 0.30, 0.65), "Vulnerable: Take +50% damage. Decays by 1 each turn."))
	if is_instance_valid(player) and player.hexes_moved_this_turn > 0:
		player_status_bar.add_child(_make_status_pill("FLOW %d" % player.hexes_moved_this_turn, Color(0.58, 0.82, 1.0), "Flow: Hexes moved this turn."))

func _refresh_powers_bar() -> void:
	if powers_bar == null:
		return
	for c in powers_bar.get_children():
		c.queue_free()
	for pt in active_powers.keys():
		var val: int = active_powers[pt]
		if val <= 0:
			continue
		var pill := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.22, 0.14, 0.28, 0.92)
		st.border_color = Color(0.92, 0.76, 0.36, 0.95)
		st.border_width_left = 1
		st.border_width_right = 1
		st.border_width_top = 1
		st.border_width_bottom = 1
		st.corner_radius_top_left = 6
		st.corner_radius_top_right = 6
		st.corner_radius_bottom_left = 6
		st.corner_radius_bottom_right = 6
		st.content_margin_left = 8
		st.content_margin_right = 8
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		pill.add_theme_stylebox_override("panel", st)
		var lbl := Label.new()
		lbl.text = "%s %d" % [AddPowerEffect.get_power_short_name(pt), val]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.modulate = Color(1.0, 0.92, 0.65)
		pill.add_child(lbl)
		powers_bar.add_child(pill)

func _get_card_intent_badges(card: Card, owner_unit: Unit = null) -> Array[Dictionary]:
	return CombatEnemyAI.get_card_intent_badges(card, owner_unit)

func _set_hovered_enemy(enemy: Unit) -> void:
	if _hovered_intent_enemy == enemy:
		return
	if is_instance_valid(_hovered_intent_enemy):
		_hovered_intent_enemy.is_highlighted = false
		_hovered_intent_enemy.queue_redraw()
	_hovered_intent_enemy = enemy if (is_instance_valid(enemy) and not enemy.is_player and enemy.hp > 0) else null
	if is_instance_valid(_hovered_intent_enemy):
		_hovered_intent_enemy.is_highlighted = true
		_hovered_intent_enemy.queue_redraw()
		if hex_field != null:
			var max_rng := _hovered_intent_enemy.attack_range
			for ec in _hovered_intent_enemy.enemy_hand:
				if ec != null:
					var cr := ec.get_enemy_target_range(false)
					if cr > 0:
						max_rng = maxi(max_rng, cr + _hovered_intent_enemy.bonus_range)
			var atk_cells: Array[Vector2i] = []
			for c in hex_field.cells.keys():
				var d := hex_field.hex_distance(_hovered_intent_enemy.board_pos, c)
				if d > 0 and d <= max_rng:
					atk_cells.append(c)
			hex_field.set_enemy_range_preview(atk_cells)
	else:
		if hex_field != null:
			hex_field.set_enemy_range_preview([])
	_update_intent_row_highlights()

func _update_intent_row_highlights() -> void:
	for e in _intent_row_panels.keys():
		var rp: PanelContainer = _intent_row_panels[e]
		if not is_instance_valid(rp) or not is_instance_valid(e):
			continue
		var is_active: bool = (_active_intent_enemy == e)
		var is_hov: bool = (_hovered_intent_enemy == e)
		var st := rp.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if st != null:
			st.border_color = Color(1.0, 0.90, 0.35) if (is_active or is_hov) else e.sin_color
			st.border_width_left = 5 if (is_active or is_hov) else 2
			st.border_width_right = 3 if is_hov else 2
			st.border_width_top = 3 if is_hov else 2
			st.border_width_bottom = 3 if is_hov else 2
			st.bg_color = Color(0.24, 0.19, 0.12, 0.95) if is_hov else Color(0.11, 0.08, 0.12, 0.92)
			rp.add_theme_stylebox_override("panel", st)

func _refresh_enemy_intents() -> void:
	if intent_list == null:
		return
	_intent_row_panels.clear()
	for c in intent_list.get_children():
		c.queue_free()

	for e in enemies:
		if not is_instance_valid(e) or e.hp <= 0:
			continue
		var is_active: bool = (_active_intent_enemy == e)
		var is_hov: bool = (_hovered_intent_enemy == e)

		var row_panel := PanelContainer.new()
		var st := row_panel.get_theme_stylebox("panel", "PanelContainer").duplicate() as StyleBoxFlat
		if st != null:
			st.border_color = Color(1.0, 0.90, 0.35) if (is_active or is_hov) else e.sin_color
			st.border_width_left = 5 if (is_active or is_hov) else 2
			st.border_width_right = 3 if is_hov else 2
			st.border_width_top = 3 if is_hov else 2
			st.border_width_bottom = 3 if is_hov else 2
			st.bg_color = Color(0.24, 0.19, 0.12, 0.95) if is_hov else Color(0.11, 0.08, 0.12, 0.92)
			st.content_margin_left = 10
			st.content_margin_right = 10
			st.content_margin_top = 8
			st.content_margin_bottom = 8
			row_panel.add_theme_stylebox_override("panel", st)
		row_panel.mouse_entered.connect(func(): _set_hovered_enemy(e))
		row_panel.mouse_exited.connect(func():
			if _hovered_intent_enemy == e:
				_set_hovered_enemy(null)
		)
		intent_list.add_child(row_panel)
		_intent_row_panels[e] = row_panel

		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 6)
		row_panel.add_child(rv)

		var top := HBoxContainer.new()
		rv.add_child(top)

		var name_lbl := Label.new()
		var summon_tag := ""
		if e.summoned_by != null and is_instance_valid(e.summoned_by):
			summon_tag = " [Summon: %s]" % e.summoned_by.unit_name.split(" ")[0]
		name_lbl.text = e.unit_name.split(" ")[0] + summon_tag + ("  [ACTING]" if is_active else "")
		name_lbl.modulate = e.sin_color.lightened(0.25)
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_lbl)

		var ai_tag := e.get_ai_tag()
		if not ai_tag.is_empty():
			var tag_pill := _make_status_pill(str(ai_tag["label"]), ai_tag["color"] as Color, str(ai_tag["tooltip"]))
			top.add_child(tag_pill)

		var path_tag := e.get_pathing_tag()
		if not path_tag.is_empty():
			var path_pill := _make_status_pill(str(path_tag["label"]), path_tag["color"] as Color, str(path_tag["tooltip"]))
			top.add_child(path_pill)

		var stat_lbl := Label.new()
		stat_lbl.theme_type_variation = &"MutedLabel"
		stat_lbl.text = "%d/%d  Wt %d" % [e.hp, e.max_hp, e.get_enemy_hand_weight()]
		stat_lbl.add_theme_font_size_override("font_size", 13)
		top.add_child(stat_lbl)

		# Enemy active status pills (Shield / Burn / Strength / Vulnerable / Stolen Souls)
		if e.shield > 0 or e.burn > 0 or e.strength != 0 or e.vulnerable > 0 or e.thorns > 0 or e.stolen_souls > 0:
			var status_row := HBoxContainer.new()
			status_row.add_theme_constant_override("separation", 5)
			rv.add_child(status_row)
			if e.shield > 0:
				status_row.add_child(_make_status_pill("SHD %d" % e.shield, Color(0.42, 0.84, 0.98), "Shield: Blocks incoming damage until the enemy's next turn."))
			if e.burn > 0:
				status_row.add_child(_make_status_pill("BRN %d" % e.burn, Color(1.0, 0.56, 0.16), "Burn: At turn start, deals full stacks to self and half stacks to all adjacent units, then decays by 1."))
			if e.stolen_souls > 0:
				status_row.add_child(_make_status_pill("SOULS %d" % e.stolen_souls, Color(1.0, 0.84, 0.28), "Stolen Souls: Slay this unit before it flees to recover them!"))
			if e.strength != 0:
				var es_lbl := "STR +%d" % e.strength if e.strength > 0 else "STR %d" % e.strength
				status_row.add_child(_make_status_pill(es_lbl, Color(1.0, 0.84, 0.32) if e.strength > 0 else Color(0.92, 0.35, 0.45), "Strength: Modifies damage dealt by this enemy."))
			if e.vulnerable > 0:
				status_row.add_child(_make_status_pill("VUL %d" % e.vulnerable, Color(0.95, 0.30, 0.65), "Vulnerable: Takes +50% damage. Decays by 1 each turn."))
			if e.thorns > 0:
				status_row.add_child(_make_status_pill("THN %d" % e.thorns, Color(0.92, 0.58, 0.28), "Thorns: Deals this much damage back to attackers."))

		# Enemy's 2-card hand as compact clickable/hoverable intent buttons
		var cards_row := HBoxContainer.new()
		cards_row.add_theme_constant_override("separation", 6)
		rv.add_child(cards_row)

		for ci in range(e.enemy_hand.size()):
			var c: Card = e.enemy_hand[ci]
			if c == null:
				continue
			var is_playing_this := (is_active and e.active_card_index == ci)
			var btn := Button.new()
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, 44)
			var b_parts: Array[String] = []
			for b in _get_card_intent_badges(c, e):
				b_parts.append(b["text"])
			btn.text = ("▶ " if is_playing_this else "") + " / ".join(b_parts.slice(0, 2))
			btn.add_theme_font_size_override("font_size", 13)
			var card_tip := "%s (Wt %d): %s" % [c.name, c.weight, c.get_description()]
			var kw_extra := Keywords.build_tooltip(c.get_description())
			if kw_extra != "":
				card_tip += "\n\n" + kw_extra
			_attach_opaque_tooltip(btn, card_tip)
			if is_playing_this:
				btn.theme_type_variation = &"AccentButton"
			elif _pinned_intent_card == c:
				btn.modulate = Color(1.0, 0.94, 0.65)
			else:
				btn.theme_type_variation = &"SecondaryButton"

			btn.mouse_entered.connect(func():
				_set_hovered_enemy(e)
				if _active_intent_card == null:
					_show_intent_preview(c, e.unit_name + " holds:")
			)
			btn.mouse_exited.connect(func():
				if _hovered_intent_enemy == e:
					_set_hovered_enemy(null)
				if _active_intent_card == null:
					if _pinned_intent_card != null:
						_show_intent_preview(_pinned_intent_card, _pinned_intent_owner)
					else:
						_hide_intent_preview()
			)
			btn.pressed.connect(func():
				if _pinned_intent_card == c:
					_pinned_intent_card = null
					_pinned_intent_owner = ""
					_hide_intent_preview()
				else:
					_pinned_intent_card = c
					_pinned_intent_owner = e.unit_name + " holds:"
					_show_intent_preview(c, _pinned_intent_owner)
				_refresh_enemy_intents()
			)
			cards_row.add_child(btn)

func _show_intent_preview(card: Card, header_text: String) -> void:
	if intent_preview_host == null or card == null:
		return
	for ch in intent_preview_host.get_children():
		ch.queue_free()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intent_preview_host.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"SubtitleLabel"
	hdr.text = header_text
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 16)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr)

	var ui := CardUI.new()
	ui.setup(card, true)
	ui.scale = Vector2(1.12, 1.12)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ui)

	intent_preview_host.visible = true
	if _pinned_intent_card == card:
		intent_preview_host.mouse_filter = Control.MOUSE_FILTER_STOP
		var close_btn := Button.new()
		close_btn.theme_type_variation = &"SecondaryButton"
		close_btn.text = "Close (Esc / Right-Click)"
		close_btn.custom_minimum_size = Vector2(0, 32)
		close_btn.pressed.connect(_unpin_intent_preview)
		vb.add_child(close_btn)
	else:
		intent_preview_host.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _unpin_intent_preview() -> void:
	_pinned_intent_card = null
	_pinned_intent_owner = ""
	_hide_intent_preview()
	_refresh_enemy_intents()

func _hide_intent_preview() -> void:
	if intent_preview_host != null:
		intent_preview_host.visible = false

func _refresh_turn_order_bar() -> void:
	if turn_order_bar == null:
		return
	for c in turn_order_bar.get_children():
		c.queue_free()

	var hdr := Label.new()
	hdr.text = "Turn Order:"
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.modulate = Color(0.95, 0.85, 0.65)
	turn_order_bar.add_child(hdr)

	# Show each living unit exactly once, sorted by current turn_order_value and tie-breaker (no guessed future draws)
	var entries: Array[Dictionary] = []
	if NetworkManager.is_multiplayer and coop_players.size() > 0:
		for pid in NetworkManager.get_ordered_peer_ids():
			var cp: Player = coop_players.get(pid, null)
			if is_instance_valid(cp) and cp.hp > 0:
				var pname := "You" if cp == player else NetworkManager.get_peer_display_name(pid).split(" ")[0]
				entries.append({"name": pname, "val": cp.turn_order_value, "last_seq": cp.last_turn_seq, "color": Color(1.0, 0.84, 0.35) if cp == player else Color(0.55, 0.88, 1.0), "is_player": true})
	elif is_instance_valid(player) and player.hp > 0:
		entries.append({"name": "You", "val": player.turn_order_value, "last_seq": player.last_turn_seq, "color": Color(1.0, 0.84, 0.35), "is_player": true})
	for e in enemies:
		if is_instance_valid(e) and e.hp > 0:
			var short_name := e.unit_name.split(" ")[0]
			entries.append({"name": short_name, "val": e.turn_order_value, "last_seq": e.last_turn_seq, "color": e.sin_color.lightened(0.2), "is_player": false})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["val"] != b["val"]:
			return a["val"] < b["val"]
		if a["last_seq"] != b["last_seq"]:
			return a["last_seq"] < b["last_seq"]
		return a["is_player"] and not b["is_player"]
	)

	for i in range(entries.size()):
		var pick: Dictionary = entries[i]
		var badge := Label.new()
		badge.text = ("%s (%d)" % [pick["name"], pick["val"]]) + ("  ›" if i < entries.size() - 1 else "")
		badge.add_theme_font_size_override("font_size", 14)
		badge.modulate = pick["color"]
		turn_order_bar.add_child(badge)

func _open_apostate_boss_upgrade_overlay(source_btn: Button = null) -> void:
	var up_layer := CanvasLayer.new()
	up_layer.layer = 24
	add_child(up_layer)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.80)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	up_layer.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	up_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(920, 540)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := Label.new()
	hdr.theme_type_variation = &"TitleLabel"
	hdr.text = "REFINE '%s'" % GameStateNode.apostate_card_name.to_upper()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.modulate = Color(0.86, 0.62, 1.0)
	vb.add_child(hdr)

	var status_lbl := Label.new()
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.add_theme_font_size_override("font_size", 18)
	status_lbl.modulate = Color(1.0, 0.88, 0.42)
	vb.add_child(status_lbl)

	var body := HBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 28)
	vb.add_child(body)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(520, 320)
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var preview_host := Control.new()
	preview_host.custom_minimum_size = Vector2(204, 260)
	body.add_child(preview_host)

	var existing_types: Array[String] = []
	for s in GameStateNode.apostate_card_specs:
		existing_types.append(str(s.get("type", "")))
	var new_offers: Array[Dictionary] = ApostateForge.roll_random_offer(3, existing_types)
	var state := {"picked_new": false}
	_rebuild_apostate_upgrade_ui(left_col, preview_host, status_lbl, source_btn, new_offers, state)

	var done_btn := Button.new()
	done_btn.theme_type_variation = &"AccentButton"
	done_btn.text = "Done"
	done_btn.custom_minimum_size = Vector2(200, 44)
	done_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done_btn.pressed.connect(func(): up_layer.queue_free())
	vb.add_child(done_btn)

func _rebuild_apostate_upgrade_ui(left_col: VBoxContainer, preview_host: Control, status_lbl: Label, source_btn: Button, new_offers: Array[Dictionary], state: Dictionary) -> void:
	var cost := ApostateForge.get_upgrade_soul_cost(GameStateNode.apostate_upgrade_count)
	status_lbl.text = "Souls: %d  •  Next Upgrade Cost: %d Souls (escalates +15 each time)" % [GameStateNode.souls, cost]
	if is_instance_valid(source_btn):
		source_btn.text = "✦ Upgrade '%s' (Souls: %d | Cost: %d+)" % [GameStateNode.apostate_card_name, GameStateNode.souls, cost]
	for ch in left_col.get_children():
		ch.queue_free()
	for ch in preview_host.get_children():
		ch.queue_free()

	var built := ApostateForge.sync_card_to_deck(GameStateNode.deck, GameStateNode.apostate_card_specs, GameStateNode.apostate_card_name)
	var cui := CardUI.new()
	cui.setup(built, true)
	cui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_host.add_child(cui)

	var ex_hdr := Label.new()
	ex_hdr.text = "Upgrade Existing Effect:"
	ex_hdr.modulate = Color(0.95, 0.85, 0.65)
	left_col.add_child(ex_hdr)
	for i in range(GameStateNode.apostate_card_specs.size()):
		var spec: Dictionary = GameStateNode.apostate_card_specs[i]
		var up_b := Button.new()
		up_b.custom_minimum_size = Vector2(500, 38)
		up_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		up_b.text = "[%d Souls]  +%d → %s" % [cost, int(spec.get("step", 1)), ApostateForge.format_spec(ApostateForge.upgrade_spec(spec))]
		up_b.disabled = (GameStateNode.souls < cost)
		up_b.pressed.connect(func():
			if GameStateNode.souls < cost:
				return
			GameStateNode.souls -= cost
			GameStateNode.apostate_upgrade_count += 1
			GameStateNode.apostate_card_specs[i] = ApostateForge.upgrade_spec(spec)
			if sfx != null:
				sfx.play("power")
			_refresh_hud()
			_rebuild_apostate_upgrade_ui(left_col, preview_host, status_lbl, source_btn, new_offers, state)
		)
		left_col.add_child(up_b)

	if not bool(state.get("picked_new", false)) and new_offers.size() > 0:
		var add_hdr := Label.new()
		add_hdr.text = "Or Add 1 of 3 New Effects:"
		add_hdr.modulate = Color(0.74, 0.90, 1.0)
		left_col.add_child(add_hdr)
		for j in range(new_offers.size()):
			var ns: Dictionary = new_offers[j]
			var add_b := Button.new()
			add_b.custom_minimum_size = Vector2(500, 38)
			add_b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			add_b.text = "[%d Souls]  ADD: %s" % [cost, ApostateForge.format_spec(ns)]
			add_b.disabled = (GameStateNode.souls < cost)
			add_b.pressed.connect(func():
				if GameStateNode.souls < cost:
					return
				GameStateNode.souls -= cost
				GameStateNode.apostate_upgrade_count += 1
				GameStateNode.apostate_card_specs.append(ns.duplicate(true))
				state["picked_new"] = true
				if sfx != null:
					sfx.play("power")
				_refresh_hud()
				_rebuild_apostate_upgrade_ui(left_col, preview_host, status_lbl, source_btn, new_offers, state)
			)
			left_col.add_child(add_b)

func _on_coop_ping_received(peer_id: int, cell: Vector2i) -> void:
	if hex_field == null or not hex_field.has_cell(cell):
		return
	var pcol := Color(1.0, 0.86, 0.35) if peer_id == multiplayer.get_unique_id() else Color(0.42, 0.90, 1.0)
	var pname := "You" if peer_id == multiplayer.get_unique_id() else NetworkManager.get_peer_display_name(peer_id).split(" ")[0]
	hex_field.add_ping(cell, pcol, pname)
	if sfx != null:
		sfx.play("select")

func _on_coop_revive_received(target_peer: int, reviver_peer: int) -> void:
	var ally: Player = coop_players.get(target_peer, null)
	if not is_instance_valid(ally) or ally.hp > 0:
		return
	ally.hp = maxi(1, int(ceil(float(ally.max_hp) * 0.25)))
	if ally == player:
		GameStateNode.current_hp = ally.hp
	hex_field.register_unit(ally, ally.board_pos)
	ally._spawn_floating_text("REVIVED!", Color(0.42, 1.0, 0.62))
	ally.queue_redraw()
	if sfx != null:
		sfx.play("heal")
	var rname := NetworkManager.get_peer_display_name(reviver_peer).split(" ")[0]
	hint_label.text = "%s revived %s!" % [rname, ally.unit_name]
	_refresh_hud()

func _inspect_enemy_card(enemy: Unit, card: Card) -> Dictionary:
	return CombatEnemyAI.inspect_enemy_card(enemy, card)

func _execute_enemy_self_effects(enemy: Unit, card: Card) -> void:
	if not is_instance_valid(enemy) or enemy.hp <= 0 or card == null:
		return
	var ctx := EffectContext.new(enemy, hex_field, enemy.board_pos, self, 0, card, 0)
	for eff in card.effects:
		if eff != null and eff.is_self_effect():
			eff.apply(ctx.with_target(enemy.board_pos, enemy))

func _play_card_sfx(card: Card, use_alt: bool, kind: StringName, is_big_card: bool) -> void:
	if sfx == null or card == null:
		return
	var cid := String(card.get_effective_id())
	if "Power" in card.tags:
		sfx.play("power")
		return
	if kind == &"move":
		sfx.play("move")
		return
	var max_rng := 0
	var has_burn := false
	for eff in card.get_effects_for_mode(use_alt):
		if eff == null:
			continue
		if eff is BurnEffect:
			has_burn = true
		if not eff.is_self_effect() and eff.get_range() > max_rng:
			max_rng = eff.get_range()
	var is_magic := (max_rng >= 2) or has_burn
	if kind == &"attack":
		if card.rarity == "Forbidden" or cid in ["crescendo", "fury_unbound", "midas_reckoning", "usurp_the_crown"]:
			sfx.play("crit")
		elif is_magic:
			if has_burn or Card.Sin.WRATH in card.sins:
				sfx.play("spell_fire")
			elif Card.Sin.GLUTTONY in card.sins or Card.Sin.PRIDE in card.sins:
				sfx.play("spell_shadow")
			else:
				sfx.play("spell_arcane")
		elif is_big_card:
			sfx.play("heavy_hit")
		else:
			sfx.play("hit")
	elif cid in ["iron_maiden", "judgement_of_thorns", "spiteful_reflection", "crown_of_nails"]:
		sfx.play("parry")
	elif is_magic:
		sfx.play("spell_arcane")
	else:
		sfx.play("shield")

func _execute_enemy_card_action(enemy: Unit, card: Card, target_player: Player, target_cell: Vector2i, play_attack_fx: bool) -> void:
	if not is_instance_valid(enemy) or enemy.hp <= 0 or card == null:
		return
	var prev_hp := target_player.hp if is_instance_valid(target_player) else 0
	var prev_shield := target_player.shield if is_instance_valid(target_player) else 0
	var prev_thorns := target_player.thorns if is_instance_valid(target_player) else 0
	if is_instance_valid(target_player):
		enemy.face_world_pos(target_player.position)
	if ("Signature" in card.tags) and enemy.has_anim("signature"):
		enemy.play_anim("signature")
	elif play_attack_fx:
		enemy.play_anim("attack")
	if play_attack_fx and is_instance_valid(target_player):
		_animate_unit_lunge(enemy, target_player.position)
		if vfx != null:
			vfx.play_card_fx(card, hex_field.map_to_global_center(target_cell), enemy.enemy_tier >= Unit.EnemyTier.ELITE, enemy.position)
		if sfx != null:
			_play_card_sfx(card, false, card.get_highlight_kind_for_mode(false), enemy.enemy_tier >= Unit.EnemyTier.ELITE)
	effect_handler.execute_card(card, enemy, target_cell, hex_field, self, 0, false, 0)
	if is_instance_valid(target_player):
		if target_player == player:
			GameStateNode.current_hp = player.hp
		var hp_lost := maxi(0, prev_hp - target_player.hp)
		var shd_lost := maxi(0, prev_shield - target_player.shield)
		var hit_total := hp_lost + shd_lost
		if hit_total > 0 and is_instance_valid(enemy) and enemy.hp > 0:
			if hex_field.get_tile_object(target_player.board_pos) == HexField.TileObject.MIRROR_SHARD:
				enemy.take_damage(3)
			var thorns_mult: int = active_powers.get(AddPowerEffect.PowerType.THORNS_ON_BLOCK, 0)
			var total_thorns: int = prev_thorns * (2 if GameStateNode.has_relic(&"bramble_crown") else 1)
			if thorns_mult > 0 and shd_lost > 0:
				total_thorns += shd_lost * thorns_mult
			if total_thorns > 0 and is_instance_valid(enemy) and enemy.hp > 0:
				enemy.take_damage(total_thorns)

func _clear_damage_preview() -> void:
	for lbl in _dmg_preview_labels:
		if is_instance_valid(lbl):
			lbl.queue_free()
	_dmg_preview_labels.clear()

func _show_damage_preview(card: Card, use_alt: bool, affected_cells: Array[Vector2i]) -> void:
	if _dmg_preview_layer == null:
		_dmg_preview_layer = CanvasLayer.new()
		_dmg_preview_layer.layer = 16
		add_child(_dmg_preview_layer)
	var seen_units: Dictionary = {}
	var hand_wt := _get_hand_weight()
	for c in affected_cells:
		var u := hex_field.get_unit_at(c) as Unit
		if not is_instance_valid(u) or u.is_player or u.hp <= 0 or seen_units.has(u):
			continue
		seen_units[u] = true
		var est := 0
		for eff in card.get_effects_for_mode(use_alt):
			if eff is DamageEffect:
				var de := eff as DamageEffect
				var per_hit := de.amount + (player.strength if is_instance_valid(player) else 0)
				per_hit += sins_played_this_turn * de.bonus_per_sin_played
				per_hit += unique_sins_this_turn.size() * de.bonus_per_unique_sin
				per_hit += hand_wt * de.bonus_per_hand_weight
				if de.max_hp_percent > 0 and is_instance_valid(player):
					per_hit += int(floor(float(player.max_hp + player.temp_hp) * float(de.max_hp_percent) / 100.0))
				if de.bonus_per_step_moved > 0 and is_instance_valid(player):
					per_hit += player.hexes_moved_this_turn * de.bonus_per_step_moved
				if de.bonus_per_distance > 0 and is_instance_valid(player):
					per_hit += hex_field.hex_distance(player.board_pos, u.board_pos) * de.bonus_per_distance
				if de.double_against_edge and hex_field.is_edge_cell(u.board_pos):
					per_hit *= 2
				var ow := de.double_at_hand_weight
				if ow > 0 and GameStateNode.has_relic(&"lead_pendulum"):
					ow = maxi(1, ow - 3)
				if ow > 0 and hand_wt >= ow:
					per_hit *= 2
				if u.vulnerable > 0:
					per_hit = int(round(float(per_hit) * 1.5))
				est += maxi(0, per_hit) * maxi(1, de.hits)
		if est <= 0:
			continue
		var lbl := Label.new()
		var will_kill := est >= (u.hp + u.shield)
		lbl.text = "KILL! (-%d)" % est if will_kill else "-%d" % est
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.modulate = Color(1.0, 0.90, 0.25) if will_kill else Color(1.0, 0.48, 0.35)
		lbl.position = u.position + Vector2(-42, -108)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dmg_preview_layer.add_child(lbl)
		_dmg_preview_labels.append(lbl)

func _create_overlay() -> VBoxContainer:
	if overlay_layer != null and is_instance_valid(overlay_layer):
		overlay_layer.queue_free()
		overlay_layer = null
	if overlay_panel != null and is_instance_valid(overlay_panel):
		overlay_panel.queue_free()
		overlay_panel = null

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
	overlay_panel.custom_minimum_size = Vector2(1240, 620)
	var st := overlay_panel.get_theme_stylebox("panel", "OverlayPanel").duplicate() as StyleBoxFlat
	if st != null:
		st.border_color = Card.SIN_COLORS.get(level.sin_type if level else Card.Sin.PRIDE, Color(0.9, 0.7, 0.2))
		overlay_panel.add_theme_stylebox_override("panel", st)
	overlay_panel.modulate.a = 0.0
	overlay_panel.scale = Vector2(0.95, 0.95)
	overlay_panel.pivot_offset = Vector2(620, 310)
	center.add_child(overlay_panel)

	if DisplayServer.get_name() != "headless":
		var otw := create_tween()
		otw.tween_property(dimmer, "color:a", 0.78, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		otw.parallel().tween_property(overlay_panel, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		otw.parallel().tween_property(overlay_panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		dimmer.color.a = 0.78
		overlay_panel.modulate.a = 1.0
		overlay_panel.scale = Vector2.ONE

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay_panel.add_child(vbox)
	return vbox

func _show_victory_overlay() -> void:
	end_turn_btn.disabled = true
	GameStateNode.clear_boss_retry()
	if GameStateNode.is_tutorial_mode:
		var prev_kind := GameStateNode.tutorial_kind
		GameStateNode.is_tutorial_mode = false
		GameStateNode.tutorial_kind = "basic"
		var tv := _create_overlay()
		var th := Label.new()
		th.theme_type_variation = &"TitleLabel"
		th.text = "TUTORIAL COMPLETE"
		th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		th.modulate = Color(1.0, 0.88, 0.42)
		tv.add_child(th)
		var ts := Label.new()
		if prev_kind == "turn_order":
			ts.text = "You mastered Card Weight & Turn Order!\nShedding heavy cards lets you steal extra turns before lethal enemy strikes."
		elif prev_kind == "mp_targeting":
			ts.text = "You claimed the Bag of Gold unscathed!\nYou mastered all 6 co-op enemy targeting modes (Nearest, Stalker, Hunter, Rival, Zealot, Breaker)."
		else:
			ts.text = "You defeated the Training Imp!\nYou're ready to ascend through four random layers of Hell."
		ts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ts.add_theme_font_size_override("font_size", 22)
		tv.add_child(ts)
		var tb := Button.new()
		tb.theme_type_variation = &"AccentButton"
		tb.text = "Back to Title"
		tb.custom_minimum_size = Vector2(260, 56)
		tb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tb.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {}))
		tv.add_child(tb)
		return
	var vbox := _create_overlay()

	var header := Label.new()
	var moral_id := str(GameStateNode.get_moral_state().get("id", "balance"))
	var unlocked_secret_act := (level != null and level.is_boss and level.act_number == 3 and GameStateNode.can_enter_secret_act() and not GameStateNode.run_won)
	if unlocked_secret_act:
		header.text = "SECRET ACT UNLOCKED — THE TRUE GATE"
	elif level != null and level.is_boss:
		var ending := "APOTHEOSIS" if (level.act_number >= 4 and moral_id == "pure") else ("REDEMPTION" if moral_id != "corrupted" else "DAMNATION")
		header.text = "EPILOGUE: %s" % ending
	else:
		header.text = "VICTORY — %s Cleared!" % (level.level_name if level else "Chamber")
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 36)
	header.modulate = Color(0.55, 0.92, 0.98) if unlocked_secret_act else Color(1.0, 0.88, 0.42)
	vbox.add_child(header)

	var sub := Label.new()
	if unlocked_secret_act:
		sub.text = "Your restraint amid the three temptations kept your soul unstained.\nBeyond the shattered seal, a hidden fourth layer opens: The True Gate. (Moral State: Pure, Virtues: %d, Souls: %d)" % [GameStateNode.virtues.size(), GameStateNode.souls]
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 22)
		vbox.add_child(sub)

		var secret_btn := Button.new()
		secret_btn.theme_type_variation = &"AccentButton"
		secret_btn.text = "Enter Secret Act 4: The True Gate"
		secret_btn.custom_minimum_size = Vector2(320, 56)
		secret_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		secret_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {}))
		vbox.add_child(secret_btn)
		return
	elif level != null and level.is_boss:
		if level.act_number >= 4 and moral_id == "pure":
			sub.text = "You stepped through the True Gate and vanquished its final warden.\nUnstained by sin, your ascent is complete. (Moral State: Pure, Virtues: %d, Souls: %d)" % [GameStateNode.virtues.size(), GameStateNode.souls]
		elif moral_id != "corrupted":
			sub.text = "Neither wholly pure nor wholly damned, you walked the razor's edge through Hell.\nYou refused the abyss, though its ash still clings to your cloak. (Moral State: On the Balance, Souls: %d)" % [GameStateNode.souls]
		else:
			sub.text = "Every dark bargain left its mark. You shattered the Warden, only to claim a throne forged from your own corruption.\nThe Seven Sins bow—and bind you in turn. (Moral State: Corrupted, Souls: %d)" % [GameStateNode.souls]
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 22)
		vbox.add_child(sub)

		var restart_btn := Button.new()
		restart_btn.theme_type_variation = &"AccentButton"
		restart_btn.text = "View Run Overview"
		restart_btn.custom_minimum_size = Vector2(260, 56)
		restart_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		restart_btn.pressed.connect(func(): EventBus.scene_change_requested.emit(Main.SCENES.RUN_OVERVIEW, {}))
		vbox.add_child(restart_btn)
		return

	var is_act_finale: bool = (GameStateNode.active_node_name == "act_finale") and (level == null or not level.is_boss)
	var act_num := level.act_number if level != null else GameStateNode.current_act
	var odds := {"Common": 0.0, "Rare": 0.72, "Forbidden": 0.28} if is_act_finale else CardLibrary.get_draft_rarity_odds(act_num)
	if is_act_finale:
		var gift_relics: Array = _RelicLib.pick_random_relics(1, GameStateNode.relics)
		if gift_relics.size() > 0:
			var gr = gift_relics[0]
			GameStateNode.add_relic(gr.id)
			var gift_lbl := Label.new()
			gift_lbl.text = "Gifted Relic: %s %s (%s) — %s" % [gr.glyph, gr.name, gr.rarity, gr.description]
			gift_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			gift_lbl.add_theme_font_size_override("font_size", 19)
			gift_lbl.modulate = gr.color.lightened(0.25)
			vbox.add_child(gift_lbl)
		if GameStateNode.selected_character_name == "Apostate" and GameStateNode.apostate_crafted:
			var up_btn := Button.new()
			up_btn.theme_type_variation = &"AccentButton"
			up_btn.text = "✦ Upgrade '%s' (Souls: %d | Cost: %d+)" % [
				GameStateNode.apostate_card_name,
				GameStateNode.souls,
				ApostateForge.get_upgrade_soul_cost(GameStateNode.apostate_upgrade_count),
			]
			up_btn.custom_minimum_size = Vector2(360, 44)
			up_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			up_btn.pressed.connect(func(): _open_apostate_boss_upgrade_overlay(up_btn))
			vbox.add_child(up_btn)
		sub.text = "Earned +%d Souls. Choose 1 Rare / Forbidden card:" % (level.reward_souls if level else 35)
	else:
		sub.text = "Earned +%d Souls. Draft 1 of 3 cards (Rare %d%%  •  Forbidden %d%%):" % [
			level.reward_souls if level else 35,
			roundi(float(odds["Rare"]) * 100.0),
			roundi(float(odds["Forbidden"]) * 100.0),
		]
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	vbox.add_child(sub)

	var choices_row := HBoxContainer.new()
	choices_row.alignment = BoxContainer.ALIGNMENT_CENTER
	choices_row.add_theme_constant_override("separation", 24)
	vbox.add_child(choices_row)

	var picked_state := {"picked": false}
	var card_uis: Array[CardUI] = []
	var skip_btn := Button.new()
	skip_btn.theme_type_variation = &"SecondaryButton"
	skip_btn.text = "Skip Draft & Return to Map"
	skip_btn.custom_minimum_size = Vector2(300, 48)
	skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip_btn.pressed.connect(func():
		NetworkManager.mark_local_node_done()
		EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})
	)

	var has_extra_rewards := is_act_finale or (level != null and level.demon_offer != "")
	var draft_cards := CardLibrary.pick_draft_choices(3, level.sin_type if level else -1, act_num, is_act_finale, GameStateNode.get_allowed_draft_sins())
	for c in draft_cards:
		var ui := CardUI.new()
		ui.setup(c, true)
		card_uis.append(ui)
		ui.clicked.connect(func(_cu):
			if picked_state["picked"]:
				return
			picked_state["picked"] = true
			GameStateNode.add_card_to_deck(c)
			if sfx != null:
				sfx.play("power")
			if not has_extra_rewards:
				NetworkManager.mark_local_node_done()
				EventBus.scene_change_requested.emit(Main.SCENES.LEVEL_SELECT, {})
				return
			sub.text = "Added '%s' to your deck! Claim any other rewards below, or continue to the map." % c.name
			sub.modulate = Color(0.65, 0.96, 0.72)
			for other_ui in card_uis:
				other_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if other_ui == ui:
					other_ui.modulate = Color(1.12, 1.08, 0.92, 1.0)
				else:
					other_ui.modulate = Color(0.45, 0.42, 0.48, 0.55)
			skip_btn.theme_type_variation = &"AccentButton"
			skip_btn.text = "Continue to Map"
		)
		choices_row.add_child(ui)

	if GameStateNode.active_node_name == "act_finale" and (level == null or not level.is_boss):
		var v_picks: Array = _RelicLib.pick_random_virtues(3, GameStateNode.virtues)
		if v_picks.size() > 0:
			var v_hdr := Label.new()
			v_hdr.text = "Optional Virtue — Accept a burden for the remainder of this run:"
			v_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v_hdr.add_theme_font_size_override("font_size", 18)
			v_hdr.modulate = Color(0.95, 0.85, 0.88)
			vbox.add_child(v_hdr)

			var v_row := HBoxContainer.new()
			v_row.alignment = BoxContainer.ALIGNMENT_CENTER
			v_row.add_theme_constant_override("separation", 12)
			vbox.add_child(v_row)

			for v in v_picks:
				var vb := Button.new()
				vb.theme_type_variation = &"SecondaryButton"
				vb.text = "%s %s\n%s" % [v.glyph, v.name, v.description]
				vb.custom_minimum_size = Vector2(280, 68)
				vb.pressed.connect(func():
					GameStateNode.add_virtue(v.id)
					for ch in v_row.get_children():
						if ch is Button:
							ch.disabled = true
					vb.text = "✓ " + v.name + " Accepted"
				)
				v_row.add_child(vb)

	if level != null and level.demon_offer != "":
		var pact_row := HBoxContainer.new()
		pact_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pact_row.add_theme_constant_override("separation", 18)
		vbox.add_child(pact_row)

		var pact_btn := Button.new()
		pact_btn.text = "Accept %s's Pact: %s" % [level.demon_name, level.demon_offer]
		pact_btn.custom_minimum_size = Vector2(640, 48)
		pact_btn.pressed.connect(func():
			var msg := GameStateNode.apply_demon_pact(level)
			pact_btn.disabled = true
			pact_btn.text = "Pact Accepted — " + msg
		)
		pact_row.add_child(pact_btn)

	var btn_bar := HBoxContainer.new()
	btn_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_bar.add_theme_constant_override("separation", 18)
	var deck_peek_btn := Button.new()
	deck_peek_btn.theme_type_variation = &"SecondaryButton"
	deck_peek_btn.text = "View Deck (%d)" % GameStateNode.deck.size()
	deck_peek_btn.custom_minimum_size = Vector2(210, 48)
	deck_peek_btn.pressed.connect(_open_deck_peek_modal)
	btn_bar.add_child(deck_peek_btn)
	btn_bar.add_child(skip_btn)
	vbox.add_child(btn_bar)

func _open_deck_peek_modal() -> void:
	var modal := CanvasLayer.new()
	modal.layer = 25
	add_child(modal)
	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.86)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.add_child(dimmer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(1060, 620)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "RUN DECK (%d cards)  •  Dominant Sin: %s" % [GameStateNode.deck.size(), GameStateNode.get_dominant_sin_name()]
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 460)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	for c in GameStateNode.deck:
		if c == null:
			continue
		var cui := CardUI.new()
		cui.setup(c, true)
		grid.add_child(cui)
	var close_btn := Button.new()
	close_btn.theme_type_variation = &"AccentButton"
	close_btn.text = "Back to Rewards"
	close_btn.custom_minimum_size = Vector2(240, 48)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func(): modal.queue_free())
	vb.add_child(close_btn)

func _open_loom_discard_picker() -> void:
	if current_hand.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		var c: Card = current_hand.pop_back()
		if c != null:
			discard_pile.append(c)
		return
	var modal := CanvasLayer.new()
	modal.layer = 22
	add_child(modal)
	var dimmer := ColorRect.new()
	dimmer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.02, 0.01, 0.03, 0.80)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	modal.add_child(dimmer)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OverlayPanel"
	panel.custom_minimum_size = Vector2(960, 420)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	var hdr := Label.new()
	hdr.theme_type_variation = &"HeaderLabel"
	hdr.text = "LOOM OF FATE — Choose 1 card to discard"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hdr)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)
	for c in current_hand:
		if c == null:
			continue
		var cui := CardUI.new()
		cui.setup(c, true)
		cui.clicked.connect(func(_cu):
			var idx := current_hand.find(c)
			if idx >= 0:
				current_hand.remove_at(idx)
				discard_pile.append(c)
			hand.display_hand(current_hand, energy)
			_refresh_hud()
			modal.queue_free()
		)
		row.add_child(cui)

func _show_defeat_overlay() -> void:
	if sfx != null:
		sfx.fade_music(-28.0, 1.0)
	end_turn_btn.disabled = true
	var vbox := _create_overlay()

	var header := Label.new()
	header.text = "DEFEATED — Claimed by %s" % (Card.SIN_NAMES.get(level.sin_type, "Hell") if level else "Hell")
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 38)
	header.modulate = Color(0.95, 0.25, 0.22)
	vbox.add_child(header)

	var sub := Label.new()
	sub.text = "Your soul sinks back into the abyss. Souls gathered: %d" % GameStateNode.souls
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	vbox.add_child(sub)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	vbox.add_child(row)

	if GameStateNode.is_tutorial_mode:
		var kind := GameStateNode.tutorial_kind
		var saved_lvl := level
		var retry_tut_btn := Button.new()
		retry_tut_btn.theme_type_variation = &"AccentButton"
		retry_tut_btn.text = "Retry Tutorial"
		retry_tut_btn.custom_minimum_size = Vector2(220, 56)
		retry_tut_btn.pressed.connect(func():
			GameStateNode.is_tutorial_mode = true
			GameStateNode.tutorial_kind = kind
			EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": saved_lvl})
		)
		row.add_child(retry_tut_btn)
	else:
		if not NetworkManager.is_multiplayer and level != null and level.is_boss and not GameStateNode.boss_retry_used and not GameStateNode.boss_start_snapshot.is_empty():
			var saved_boss_lvl := level
			var repeat_btn := Button.new()
			repeat_btn.theme_type_variation = &"AccentButton"
			repeat_btn.text = "Repeat Fight"
			repeat_btn.tooltip_text = "One final try with your exact stats from the start of this boss fight."
			repeat_btn.custom_minimum_size = Vector2(220, 56)
			repeat_btn.pressed.connect(func():
				GameStateNode.boss_retry_used = true
				GameStateNode.restore_boss_start_snapshot()
				EventBus.scene_change_requested.emit(Main.SCENES.GAME, {"level": saved_boss_lvl})
			)
			row.add_child(repeat_btn)

		var retry_btn := Button.new()
		retry_btn.theme_type_variation = &"SecondaryButton" if (not NetworkManager.is_multiplayer and level != null and level.is_boss and not GameStateNode.boss_retry_used) else &"AccentButton"
		retry_btn.text = "Run Overview"
		retry_btn.custom_minimum_size = Vector2(220, 56)
		retry_btn.pressed.connect(func():
			GameStateNode.clear_boss_retry()
			EventBus.scene_change_requested.emit(Main.SCENES.RUN_OVERVIEW, {})
		)
		row.add_child(retry_btn)

	var title_btn := Button.new()
	title_btn.theme_type_variation = &"SecondaryButton"
	title_btn.text = "Title Screen"
	title_btn.custom_minimum_size = Vector2(200, 56)
	title_btn.pressed.connect(func():
		GameStateNode.clear_boss_retry()
		EventBus.scene_change_requested.emit(Main.SCENES.TITLE, {})
	)
	row.add_child(title_btn)

func _on_hex_hovered(cell: Vector2i) -> void:
	# Allow hovering enemies directly on the board (even while moving) to check their attack range
	if hex_field != null:
		var hov_u = hex_field.get_unit_at(cell)
		if hov_u is Unit and is_instance_valid(hov_u) and not (hov_u as Unit).is_player and (hov_u as Unit).hp > 0:
			_set_hovered_enemy(hov_u as Unit)
		elif _hovered_intent_enemy != null:
			_set_hovered_enemy(null)
	# Live AoE area preview + Damage/KILL preview when hovering a valid target hex
	_clear_damage_preview()
	var preview_card: Card = _pending_followup_card if _pending_followup_card != null else selected_card
	var preview_alt: bool = _pending_followup_use_alt if _pending_followup_card != null else selected_use_alt
	if preview_card != null and is_instance_valid(player) and hex_field != null:
		var tt := preview_card.get_followup_target_type(preview_alt) if _pending_followup_card != null else preview_card.get_primary_target_type(preview_alt)
		var p_kind := preview_card.get_followup_highlight_kind(preview_alt) if _pending_followup_card != null else preview_card.get_highlight_kind_for_mode(preview_alt)
		if valid_target_cells.has(cell):
			var affected: Array[Vector2i] = [cell]
			if tt != null and tt.area_type != TargetType.AreaType.SINGLE:
				affected = tt.get_affected_cells(player.board_pos, cell, hex_field)
				hex_field.set_aoe_preview(affected)
			else:
				hex_field.set_aoe_preview([])
			if p_kind == &"attack":
				_show_damage_preview(preview_card, preview_alt, affected)
		else:
			hex_field.set_aoe_preview([])
	if board_inspector_panel == null or board_inspector_vbox == null:
		return
	if _pinned_inspector_unit != null and (not is_instance_valid(_pinned_inspector_unit) or _pinned_inspector_unit.hp <= 0):
		_pinned_inspector_unit = null
	if not hex_field.has_cell(cell):
		if _pinned_inspector_unit != null:
			var pobj := hex_field.get_tile_object(_pinned_inspector_unit.board_pos)
			_render_board_inspector(_pinned_inspector_unit, pobj, true)
		else:
			board_inspector_panel.visible = false
		return
	var u := hex_field.get_unit_at(cell) as Unit
	var obj := hex_field.get_tile_object(cell)
	if u == null and obj == HexField.TileObject.NONE:
		if _pinned_inspector_unit != null:
			var pobj := hex_field.get_tile_object(_pinned_inspector_unit.board_pos)
			_render_board_inspector(_pinned_inspector_unit, pobj, true)
		else:
			board_inspector_panel.visible = false
		return
	_render_board_inspector(u, obj, u != null and u == _pinned_inspector_unit)

func _clear_pinned_inspector() -> void:
	_pinned_inspector_unit = null
	if board_inspector_panel != null:
		board_inspector_panel.visible = false

func _refresh_board_inspector_if_pinned() -> void:
	if _pinned_inspector_unit == null or board_inspector_panel == null or hex_field == null:
		return
	if not is_instance_valid(_pinned_inspector_unit) or _pinned_inspector_unit.hp <= 0:
		_clear_pinned_inspector()
		return
	if board_inspector_panel.visible:
		var pobj := hex_field.get_tile_object(_pinned_inspector_unit.board_pos)
		_render_board_inspector(_pinned_inspector_unit, pobj, true)

func _render_board_inspector(u: Unit, obj: int, is_pinned: bool = false) -> void:
	if board_inspector_panel == null or board_inspector_vbox == null:
		return
	for c in board_inspector_vbox.get_children():
		c.queue_free()

	if is_instance_valid(u):
		var hdr := Label.new()
		hdr.theme_type_variation = &"SubtitleLabel"
		hdr.text = u.unit_name
		hdr.add_theme_font_size_override("font_size", 18)
		board_inspector_vbox.add_child(hdr)

		if not u.is_player and u.flavor_text != "":
			var flv := Label.new()
			flv.text = u.flavor_text
			flv.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			flv.add_theme_font_size_override("font_size", 13)
			flv.modulate = Color(0.84, 0.78, 0.70)
			board_inspector_vbox.add_child(flv)

		var meta := Label.new()
		meta.theme_type_variation = &"MutedLabel"
		var tier_txt := u.get_tier_label()
		meta.text = ("[%s]  " % tier_txt if tier_txt != "" else "") + "HP %d/%d  •  ATK %d  •  RNG %d" % [u.hp, u.max_hp, u.attack_damage, u.attack_range]
		meta.add_theme_font_size_override("font_size", 14)
		board_inspector_vbox.add_child(meta)

		if not u.is_player:
			var wt_lbl := Label.new()
			wt_lbl.theme_type_variation = &"MutedLabel"
			wt_lbl.text = "Hand Weight: %d  •  Base Turn Wt: %d" % [u.get_enemy_hand_weight(), u.base_turn_weight]
			wt_lbl.add_theme_font_size_override("font_size", 13)
			board_inspector_vbox.add_child(wt_lbl)

			var tgt_info: Dictionary = u.get_ai_tag()
			var tgt_tip := str(tgt_info.get("tooltip", "")) if not tgt_info.is_empty() else "Nearest: Targets the closest player (respects Taunt)."
			var tgt_lbl := Label.new()
			tgt_lbl.text = tgt_tip
			tgt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tgt_lbl.add_theme_font_size_override("font_size", 13)
			tgt_lbl.modulate = (tgt_info.get("color", Color(0.95, 0.78, 0.42)) as Color).lightened(0.22)
			board_inspector_vbox.add_child(tgt_lbl)

		if u.shield > 0:
			var sl := Label.new()
			sl.text = "Shield (%d): Absorbs incoming damage until next turn." % u.shield
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.add_theme_font_size_override("font_size", 13)
			sl.modulate = Color(0.55, 0.88, 1.0)
			board_inspector_vbox.add_child(sl)
		if u.strength != 0:
			var strl := Label.new()
			strl.text = "Strength (%+d): Modifies attack damage dealt." % u.strength
			strl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			strl.add_theme_font_size_override("font_size", 13)
			strl.modulate = Color(1.0, 0.86, 0.42)
			board_inspector_vbox.add_child(strl)
		if u.burn > 0:
			var bl := Label.new()
			bl.text = "Burn (%d): Turn start deals %d to self and %d to adjacent units, then decays by 1." % [u.burn, u.burn, int(floor(float(u.burn) * 0.5))]
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.add_theme_font_size_override("font_size", 13)
			bl.modulate = Color(1.0, 0.58, 0.24)
			board_inspector_vbox.add_child(bl)
		if u.vulnerable > 0:
			var vl := Label.new()
			vl.text = "Vulnerable (%d): Takes +50%% damage. Decays by 1 each turn." % u.vulnerable
			vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vl.add_theme_font_size_override("font_size", 13)
			vl.modulate = Color(0.95, 0.42, 0.72)
			board_inspector_vbox.add_child(vl)
		if u.thorns > 0:
			var thl := Label.new()
			thl.text = "Thorns (%d): Deals %d damage back to attackers. Taking HP damage reduces Thorns by half the damage (rounded up)." % [u.thorns, u.thorns]
			thl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			thl.add_theme_font_size_override("font_size", 13)
			thl.modulate = Color(0.92, 0.62, 0.34)
			board_inspector_vbox.add_child(thl)
		if u.temp_hp > 0:
			var tmpl := Label.new()
			tmpl.text = "Temp HP (%d): Absorbed after Shield, before HP." % u.temp_hp
			tmpl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tmpl.add_theme_font_size_override("font_size", 13)
			tmpl.modulate = Color(0.45, 0.92, 0.58)
			board_inspector_vbox.add_child(tmpl)
		if u.taunt > 0:
			var tntl := Label.new()
			tntl.text = "Taunt (%d): Enemies prioritize targeting this unit." % u.taunt
			tntl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tntl.add_theme_font_size_override("font_size", 13)
			tntl.modulate = Color(1.0, 0.48, 0.48)
			board_inspector_vbox.add_child(tntl)
		if u.elusive > 0:
			var elvl := Label.new()
			elvl.text = "Elusive (%d): Slips to a free hex away when an enemy steps adjacent." % u.elusive
			elvl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			elvl.add_theme_font_size_override("font_size", 13)
			elvl.modulate = Color(0.95, 0.52, 0.85)
			board_inspector_vbox.add_child(elvl)
		if u.summoned_by != null and is_instance_valid(u.summoned_by):
			var suml := Label.new()
			suml.text = "Summon: Bound to %s. Dies when summoner falls." % u.summoned_by.unit_name
			suml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			suml.add_theme_font_size_override("font_size", 13)
			suml.modulate = Color(0.84, 0.62, 1.0)
			board_inspector_vbox.add_child(suml)

	if obj != HexField.TileObject.NONE:
		var info := _get_hazard_info(obj)
		if is_instance_valid(u):
			var sep := HSeparator.new()
			board_inspector_vbox.add_child(sep)
		var hhdr := Label.new()
		hhdr.theme_type_variation = &"SubtitleLabel"
		hhdr.text = info["name"]
		hhdr.add_theme_font_size_override("font_size", 17)
		board_inspector_vbox.add_child(hhdr)

		var hdesc := Label.new()
		hdesc.text = info["desc"]
		hdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hdesc.add_theme_font_size_override("font_size", 14)
		hdesc.modulate = Color(0.92, 0.88, 0.82)
		board_inspector_vbox.add_child(hdesc)

	if is_pinned:
		var pin_lbl := Label.new()
		pin_lbl.theme_type_variation = &"MutedLabel"
		pin_lbl.text = "Pinned — click empty hex or Esc to close"
		pin_lbl.add_theme_font_size_override("font_size", 11)
		board_inspector_vbox.add_child(pin_lbl)

	board_inspector_panel.visible = true

func _get_hazard_info(obj: int) -> Dictionary:
	match obj:
		HexField.TileObject.EMBER_PIT:
			return {"name": "Ember Pit", "desc": "Hazard: Entering deals 3 damage and applies 2 Burn."}
		HexField.TileObject.CRACKED_PILLAR:
			return {"name": "Cracked Pillar", "desc": "Obstacle: Blocks movement and line of sight."}
		HexField.TileObject.CURSED_MIRE:
			return {"name": "Cursed Mire", "desc": "Hazard: Moving onto this hex adds +2 Weight to the movement card."}
		HexField.TileObject.SOUL_URN:
			return {"name": "Soul Urn", "desc": "Interactable: Entering shatters the urn and heals 5 HP."}
		HexField.TileObject.MIRROR_SHARD:
			return {"name": "Mirror Shard", "desc": "Interactable: Standing here reflects 3 damage back to attackers."}
		HexField.TileObject.BELL_OF_ASH:
			return {"name": "Bell of Ash", "desc": "Interactable: Entering rings the bell and pushes all units within 2 hexes back by 1."}
		HexField.TileObject.ABYSS_PIT:
			return {"name": "Abyssal Pit", "desc": "Lethal Hazard: Any unit pushed or stepping here falls to instant death!"}
		HexField.TileObject.BOMB_KEG:
			return {"name": "Powder Keg", "desc": "Explosive: Entering or pushing a unit here detonates in radius 1 for 14 damage + 2 Burn!"}
		HexField.TileObject.GOLD_BAG:
			return {"name": "Bag of Gold", "desc": "Tutorial Goal: Step onto this hex without being hit to win the Co-op Targeting Tutorial!"}
		_:
			return {"name": "Empty Hex", "desc": ""}
